import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:path/path.dart' as p;
import 'package:receipt_keeper/data/local/hive_init.dart';
import 'package:receipt_keeper/data/local/receipt_hive_model.dart';
import 'package:receipt_keeper/data/storage/backup_archive_service.dart';
import 'package:receipt_keeper/domain/entities/ocr_document.dart';
import 'package:receipt_keeper/domain/entities/receipt.dart';
import 'package:receipt_keeper/domain/entities/receipt_category.dart';
import 'package:receipt_keeper/domain/repositories/image_storage.dart';
import 'package:receipt_keeper/domain/repositories/notification_scheduler.dart';
import 'package:receipt_keeper/domain/repositories/receipt_repository.dart';
import 'package:receipt_keeper/domain/services/receipt_query_engine.dart';
import 'package:receipt_keeper/domain/services/receipt_text_parser.dart';
import 'package:timezone/data/latest.dart' as tz_full;
import 'package:timezone/data/latest_10y.dart' as tz_10y;
import 'package:timezone/timezone.dart' as tz;

/// Exact pre-optimization (commit `ad6cba1`) 13-pass Turkish search normalizer
/// kept strictly inside this benchmark for apples-to-apples comparison.
String _legacyNormalizeSearchText(String input) {
  return input
      .replaceAll('İ', 'i')
      .replaceAll('I', 'i')
      .replaceAll('ı', 'i')
      .replaceAll('Ğ', 'g')
      .replaceAll('ğ', 'g')
      .replaceAll('Ü', 'u')
      .replaceAll('ü', 'u')
      .replaceAll('Ş', 's')
      .replaceAll('ş', 's')
      .replaceAll('Ö', 'o')
      .replaceAll('ö', 'o')
      .replaceAll('Ç', 'c')
      .replaceAll('ç', 'c')
      .toLowerCase()
      .trim();
}

double _median(List<double> values) {
  final sorted = List<double>.of(values)..sort();
  final mid = sorted.length ~/ 2;
  return sorted.length.isOdd
      ? sorted[mid]
      : (sorted[mid - 1] + sorted[mid]) / 2.0;
}

class _BenchReceiptRepo implements ReceiptRepository {
  _BenchReceiptRepo(this._items);
  final List<Receipt> _items;

  @override
  List<Receipt> getAll() => List<Receipt>.unmodifiable(_items);

  @override
  Receipt? getById(String id) {
    for (final r in _items) {
      if (r.id == id) return r;
    }
    return null;
  }

  @override
  Stream<List<Receipt>> watchAll() => Stream.value(getAll());

  @override
  Future<void> save(Receipt receipt) async {}

  @override
  Future<void> delete(String id) async {}
}

class _BenchImageStorage implements ImageStorage {
  @override
  Future<String> persistImage({
    required String sourcePath,
    required String receiptId,
  }) async {
    return sourcePath;
  }

  @override
  Future<void> deleteImage(String? storedPath) async {}

  @override
  Future<bool> exists(String? storedPath) async =>
      storedPath != null && File(storedPath).existsSync();

  @override
  Future<int> purgeOrphanedImages(Set<String> activeImagePaths) async => 0;
}

class _NoopNotificationScheduler implements NotificationScheduler {
  @override
  Future<void> initialize() async {}

  @override
  Future<bool> requestPermissions() async => true;

  @override
  Future<void> scheduleExpiryReminders(
    Receipt receipt, {
    List<int> leadDays = const [30, 7, 1],
  }) async {}

  @override
  Future<void> cancelReminders(
    String receiptId, {
    List<int> leadDays = const [30, 7, 1],
  }) async {}

  @override
  Stream<String> get notificationTaps => const Stream<String>.empty();

  @override
  Future<String?> getInitialNotificationReceiptId() async => null;
}

/// Measures the maximum main-isolate event-loop stall (in milliseconds) while
/// [action] executes, using a 10ms periodic heartbeat timer.
Future<({double wallMs, double maxStallMs, int ticks})> _measureWithUiWatchdog(
  Future<void> Function() action,
) async {
  const tickIntervalMs = 10;
  var ticks = 0;
  var maxStallUs = 0;
  final tickWatch = Stopwatch()..start();
  final wallWatch = Stopwatch()..start();

  final timer = Timer.periodic(const Duration(milliseconds: tickIntervalMs), (
    _,
  ) {
    final elapsedUs = tickWatch.elapsedMicroseconds;
    tickWatch.reset();
    ticks++;
    final stallUs = elapsedUs - (tickIntervalMs * 1000);
    if (stallUs > maxStallUs) maxStallUs = stallUs;
  });

  try {
    await action();
    await Future<void>.delayed(const Duration(milliseconds: 25));
  } finally {
    timer.cancel();
    wallWatch.stop();
  }

  return (
    wallMs: wallWatch.elapsedMicroseconds / 1000.0,
    maxStallMs: maxStallUs / 1000.0,
    ticks: ticks,
  );
}

/// Exact pre-optimization (commit `ad6cba1`) synchronous main-isolate ZIP +
/// SHA-256 export routine for 50-receipt comparison.
Future<void> _legacyMainIsolateZipExport({
  required List<Receipt> receipts,
  required String outputPath,
}) async {
  final archive = Archive();
  final checksums = <String, String>{};
  final payloadList = <Map<String, dynamic>>[];

  for (final r in receipts) {
    String? imgEntry;
    if (r.imagePath != null) {
      final bytes = await File(r.imagePath!).readAsBytes();
      imgEntry = 'images/${r.id}.jpg';
      checksums[imgEntry] = sha256.convert(bytes).toString();
      archive.addFile(ArchiveFile(imgEntry, bytes.length, bytes));
    }
    payloadList.add({
      'id': r.id,
      'title': r.title,
      'purchaseDate': r.purchaseDate.toIso8601String(),
      'warrantyMonths': r.warrantyMonths,
      'storeName': r.storeName,
      'amount': r.amount,
      'currency': r.currency,
      'category': r.category.storageKey,
      'imageEntry': imgEntry,
    });
  }

  final receiptsBytes = utf8.encode(jsonEncode(payloadList));
  checksums['receipts.json'] = sha256.convert(receiptsBytes).toString();
  archive.addFile(
    ArchiveFile('receipts.json', receiptsBytes.length, receiptsBytes),
  );

  final manifestBytes = utf8.encode(
    jsonEncode({
      'formatVersion': 1,
      'receiptCount': receipts.length,
      'checksums': checksums,
    }),
  );
  archive.addFile(
    ArchiveFile('manifest.json', manifestBytes.length, manifestBytes),
  );

  final zipped = ZipEncoder().encode(archive);
  await File(outputPath).writeAsBytes(zipped, flush: true);
}

void main() {
  test(
    'Optimization Benchmark 1: Cold-start critical path (50 Hive receipts + TZ DB)',
    () async {
      final tempDir = await Directory.systemTemp.createTemp('rk_coldstart_');
      addTearDown(() async {
        await Hive.close();
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      // Seed a realistic 50-receipt Hive database on disk, then close completely.
      final seed = await initHive(testDirectoryPath: tempDir.path);
      for (var i = 0; i < 50; i++) {
        await seed.receiptsBox.put(
          'seed-$i',
          ReceiptHiveModel.fromDomain(
            Receipt(
              id: 'seed-$i',
              title: 'Device #$i',
              purchaseDate: DateTime(2025, (i % 12) + 1, (i % 27) + 1),
              warrantyMonths: 24,
              storeName: 'Teknosa',
              amount: 14999.0 + i * 100,
              currency: 'TRY',
              category: ReceiptCategory.electronics,
              serialNumber: 'SN-$i',
              extractedOcrText: 'TEKNOSA TOPLAM 15000 TL 24 AY GARANTI',
            ),
          ),
        );
      }
      await seed.settingsBox.put('themeMode', 'system');
      await seed.settingsBox.put('localeCode', 'en');
      await Hive.close();

      // Measure Hive cold-open on the main isolate (sequential vs parallel)
      // and isolated timezone DB initialization (full vs 10y) across 5 trials.
      final seqHiveMs = <double>[];
      final parHiveMs = <double>[];
      final fullTzMs = <double>[];
      final compactTzMs = <double>[];
      var fullTransitions = 0;
      var compactTransitions = 0;

      for (var trial = 0; trial < 5; trial++) {
        // BEFORE (`ad6cba1`): 3 sequential Hive box opens.
        final seqSw = Stopwatch()..start();
        Hive.init(tempDir.path);
        if (!Hive.isAdapterRegistered(0)) {
          Hive.registerAdapter(ReceiptHiveModelAdapter());
        }
        await Hive.openBox<dynamic>(appMetaBoxName);
        await Hive.openBox<dynamic>(appSettingsBoxName);
        await Hive.openBox<ReceiptHiveModel>(receiptsBoxName);
        seqSw.stop();
        await Hive.close();
        seqHiveMs.add(seqSw.elapsedMicroseconds / 1000.0);

        // AFTER (`78a0b6d` / `v2.1.0`): parallel Future.wait Hive box opens.
        final parSw = Stopwatch()..start();
        await initHive(testDirectoryPath: tempDir.path);
        parSw.stop();
        await Hive.close();
        parHiveMs.add(parSw.elapsedMicroseconds / 1000.0);

        // BEFORE (`ad6cba1`): blocking full TZ DB load before runApp.
        final fullTz = await Isolate.run(() {
          final sw = Stopwatch()..start();
          tz_full.initializeTimeZones();
          sw.stop();
          var transitions = 0;
          for (final loc in tz.timeZoneDatabase.locations.values) {
            transitions += loc.transitionAt.length;
          }
          return (
            ms: sw.elapsedMicroseconds / 1000.0,
            transitions: transitions,
          );
        });
        fullTzMs.add(fullTz.ms);
        fullTransitions = fullTz.transitions;

        // AFTER (`78a0b6d` / `v2.1.0`): compact 10-year TZ DB deferred post-frame.
        final compactTz = await Isolate.run(() {
          final sw = Stopwatch()..start();
          tz_10y.initializeTimeZones();
          sw.stop();
          var transitions = 0;
          for (final loc in tz.timeZoneDatabase.locations.values) {
            transitions += loc.transitionAt.length;
          }
          return (
            ms: sw.elapsedMicroseconds / 1000.0,
            transitions: transitions,
          );
        });
        compactTzMs.add(compactTz.ms);
        compactTransitions = compactTz.transitions;
      }

      final medSeqHive = _median(seqHiveMs);
      final medParHive = _median(parHiveMs);
      final medFullTz = _median(fullTzMs);
      final medCompactTz = _median(compactTzMs);
      final medBeforeCritical = medSeqHive + medFullTz;
      final medAfterCritical =
          medParHive; // TZ + notifications deferred post-frame.
      final coldReductionPct =
          (1.0 - medAfterCritical / medBeforeCritical) * 100.0;
      final transitionReductionPct =
          (1.0 - compactTransitions / fullTransitions) * 100.0;

      // ignore: avoid_print
      print(
        '\n=== Cold-Start Critical Path Benchmark (50 Hive receipts, median of 5 trials) ===\n'
        'Hive open (sequential -> parallel): ${medSeqHive.toStringAsFixed(2)} ms -> ${medParHive.toStringAsFixed(2)} ms\n'
        'TZ DB     (latest -> latest_10y)  : ${medFullTz.toStringAsFixed(2)} ms ($fullTransitions transitions) -> '
        '${medCompactTz.toStringAsFixed(2)} ms ($compactTransitions transitions, -${transitionReductionPct.toStringAsFixed(1)}%)\n'
        'Dart time-to-runApp critical path : ${medBeforeCritical.toStringAsFixed(2)} ms -> ${medAfterCritical.toStringAsFixed(2)} ms '
        '(-${coldReductionPct.toStringAsFixed(1)}%, ${(medBeforeCritical / medAfterCritical).toStringAsFixed(2)}x faster)',
      );

      expect(medAfterCritical, lessThan(medBeforeCritical));
      expect(compactTransitions, lessThan(fullTransitions));
    },
  );

  test(
    'Optimization Benchmark 2: 50-receipt ZIP backup (main isolate vs Isolate.run)',
    () async {
      final tempDir = await Directory.systemTemp.createTemp('rk_bench_50_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final imagesDir = await Directory(p.join(tempDir.path, 'imgs')).create();
      final outV1Dir = await Directory(p.join(tempDir.path, 'out_v1')).create();
      final outV2Dir = await Directory(p.join(tempDir.path, 'out_v2')).create();
      final rng = Random(42);
      final receipts = <Receipt>[];

      // 50 realistic receipts with ~100 KB incompressible JPEG-like media each (~5 MB total).
      for (var i = 0; i < 50; i++) {
        final bytes = Uint8List(100 * 1024);
        for (var j = 0; j < bytes.length; j += 4) {
          final v = rng.nextInt(0x7fffffff);
          bytes[j] = v & 0xff;
          bytes[j + 1] = (v >> 8) & 0xff;
          bytes[j + 2] = (v >> 16) & 0xff;
          bytes[j + 3] = (v >> 24) & 0xff;
        }
        final imgPath = p.join(imagesDir.path, 'receipt_$i.jpg');
        await File(imgPath).writeAsBytes(bytes, flush: false);

        receipts.add(
          Receipt(
            id: 'bench-$i',
            title: 'Electronics Item #$i — Türkçe Garanti Belgesi',
            purchaseDate: DateTime(2025, (i % 12) + 1, (i % 27) + 1),
            warrantyMonths: 24,
            storeName: i.isEven ? 'Teknosa Mağazası' : 'MediaMarkt Türkiye',
            amount: 4999.90 + (i * 150),
            currency: 'TRY',
            category: ReceiptCategory.electronics,
            serialNumber: 'SN-2025-${100000 + i}',
            imagePath: imgPath,
            extractedOcrText: 'TEKNOSA A.S. TOPLAM 5499,90 TL 24 AY GARANTI',
          ),
        );
      }

      final repo = _BenchReceiptRepo(receipts);
      final storage = _BenchImageStorage();
      final backupService = BackupArchiveService(
        repository: repo,
        imageStorage: storage,
        notificationScheduler: _NoopNotificationScheduler(),
        tempDirectoryProvider: () async => tempDir,
      );

      // 1) Pre-optimization: synchronous ZIP + SHA-256 on the main isolate.
      final legacyOut = p.join(tempDir.path, 'legacy_50.zip');
      final legacyMetrics = await _measureWithUiWatchdog(
        () => _legacyMainIsolateZipExport(
          receipts: receipts,
          outputPath: legacyOut,
        ),
      );

      // 2) Post-optimization: standard SHA-256 ZIP v1 offloaded to Isolate.run.
      late String v1Path;
      final isolateV1Metrics = await _measureWithUiWatchdog(() async {
        final res = await backupService.exportBackup(outputDirectory: outV1Dir);
        v1Path = res.archivePath;
      });

      // 3) v2.1.0: AES-256-GCM + PBKDF2-HMAC-SHA256 encrypted ZIP v2 offloaded to Isolate.run.
      late String v2Path;
      final isolateV2Metrics = await _measureWithUiWatchdog(() async {
        final res = await backupService.exportBackup(
          outputDirectory: outV2Dir,
          password: 'BenchmarkStrongPassword!2026',
        );
        v2Path = res.archivePath;
      });

      final sizeMb = (await File(v1Path).length()) / (1024 * 1024);

      // ignore: avoid_print
      print(
        '\n=== 50-Receipt (~${sizeMb.toStringAsFixed(2)} MB) ZIP Backup Benchmark ===\n'
        'Main-isolate ZIP v1 (before) : wall=${legacyMetrics.wallMs.toStringAsFixed(1)} ms | '
        'max UI-thread stall=${legacyMetrics.maxStallMs.toStringAsFixed(1)} ms (ticks=${legacyMetrics.ticks})\n'
        'Isolate.run  ZIP v1 (after)  : wall=${isolateV1Metrics.wallMs.toStringAsFixed(1)} ms | '
        'max UI-thread stall=${isolateV1Metrics.maxStallMs.toStringAsFixed(1)} ms (ticks=${isolateV1Metrics.ticks})\n'
        'Isolate.run  AES-GCM v2      : wall=${isolateV2Metrics.wallMs.toStringAsFixed(1)} ms | '
        'max UI-thread stall=${isolateV2Metrics.maxStallMs.toStringAsFixed(1)} ms (ticks=${isolateV2Metrics.ticks})',
      );

      expect(await File(v1Path).exists(), isTrue);
      expect(await File(v2Path).exists(), isTrue);
      expect(isolateV1Metrics.maxStallMs, lessThan(legacyMetrics.maxStallMs));
    },
  );

  test(
    'Optimization Benchmark 3: Single-pass Turkish search normalizer & parser throughput',
    () {
      final samples = List<String>.generate(
        500,
        (i) =>
            'İSTANBUL ÇAĞLAYAN MAĞAZASI — BÜYÜK ÖZEL ÜRÜN #$i ŞUBESİ GARANTİ BELGESİ',
      );

      // Warmup both implementations.
      for (final s in samples) {
        _legacyNormalizeSearchText(s);
        ReceiptQueryEngine.normalizeSearchText(s);
      }

      const iterations = 40; // 20,000 normalizations each.
      final legacySw = Stopwatch()..start();
      var legacyChecksum = 0;
      for (var iter = 0; iter < iterations; iter++) {
        for (final s in samples) {
          legacyChecksum += _legacyNormalizeSearchText(s).length;
        }
      }
      legacySw.stop();

      final optimizedSw = Stopwatch()..start();
      var optimizedChecksum = 0;
      for (var iter = 0; iter < iterations; iter++) {
        for (final s in samples) {
          optimizedChecksum += ReceiptQueryEngine.normalizeSearchText(s).length;
        }
      }
      optimizedSw.stop();

      expect(optimizedChecksum, legacyChecksum);

      final speedup =
          legacySw.elapsedMicroseconds / optimizedSw.elapsedMicroseconds;

      // Benchmark hoisted-RegExp ReceiptTextParser across 42 corpus receipts × 50 iterations.
      final corpusFile = File('test/benchmarks/fixtures/receipt_corpus.json');
      final fixtures = (jsonDecode(corpusFile.readAsStringSync()) as List)
          .cast<Map<String, dynamic>>();
      final docs = fixtures.map((item) {
        if (item.containsKey('spatialLines')) {
          final rawSpatial = (item['spatialLines'] as List<dynamic>)
              .cast<Map<String, dynamic>>();
          final lines = rawSpatial.map((entry) {
            final box = (entry['box'] as List<dynamic>)
                .map((n) => (n as num).toDouble())
                .toList();
            return OcrLine(
              text: entry['text'] as String,
              boundingBox: OcrBoundingBox(
                left: box[0],
                top: box[1],
                right: box[2],
                bottom: box[3],
              ),
            );
          }).toList();
          return OcrDocument(
            rawText: lines.map((l) => l.text).join('\n'),
            lines: lines,
          );
        }
        return OcrDocument.fromRawText(item['rawText'] as String);
      }).toList();

      final refDate = DateTime(2026, 11, 30);
      for (final d in docs) {
        ReceiptTextParser.parse(d, referenceDate: refDate);
      }

      const parseRuns = 50; // 2,100 receipt parses.
      final parseSw = Stopwatch()..start();
      var parsedCount = 0;
      for (var run = 0; run < parseRuns; run++) {
        for (final d in docs) {
          final res = ReceiptTextParser.parse(d, referenceDate: refDate);
          if (res.storeName != null) parsedCount++;
        }
      }
      parseSw.stop();
      expect(parsedCount, parseRuns * docs.length);

      final legacyMs = legacySw.elapsedMicroseconds / 1000.0;
      final optMs = optimizedSw.elapsedMicroseconds / 1000.0;
      final parseTotalMs = parseSw.elapsedMicroseconds / 1000.0;
      final parseMeanUs =
          parseSw.elapsedMicroseconds / (parseRuns * docs.length);

      // ignore: avoid_print
      print(
        '\n=== Single-Pass Search Normalizer & OCR Parser Benchmark ===\n'
        'normalizeSearchText (20,000 calls): '
        'before=${legacyMs.toStringAsFixed(2)} ms | '
        'after=${optMs.toStringAsFixed(2)} ms | '
        'speedup=${speedup.toStringAsFixed(2)}x\n'
        'ReceiptTextParser (2,100 corpus parses): '
        'total=${parseTotalMs.toStringAsFixed(2)} ms | '
        'mean=${parseMeanUs.toStringAsFixed(1)} us/receipt',
      );

      expect(
        optimizedSw.elapsedMicroseconds,
        lessThan(legacySw.elapsedMicroseconds),
      );
    },
  );
}

import 'package:hive_ce_flutter/hive_flutter.dart';

import 'receipt_hive_model.dart';

const String receiptsBoxName = 'receipts';
const String appMetaBoxName = 'app_meta';
const String appSettingsBoxName = 'app_settings';
const String schemaVersionKey = 'schema_version';
const int currentSchemaVersion = 3;

/// Opened Hive boxes produced by [initHive].
class HiveBootstrapResult {
  const HiveBootstrapResult({
    required this.receiptsBox,
    required this.settingsBox,
    required this.metaBox,
  });

  final Box<ReceiptHiveModel> receiptsBox;
  final Box<dynamic> settingsBox;
  final Box<dynamic> metaBox;
}

/// Bootstraps Hive CE, registers adapters idempotently, opens all boxes in
/// parallel for fast cold starts, and updates schema metadata if needed.
Future<HiveBootstrapResult> initHive({String? testDirectoryPath}) async {
  if (testDirectoryPath != null) {
    Hive.init(testDirectoryPath);
  } else {
    await Hive.initFlutter();
  }

  if (!Hive.isAdapterRegistered(0)) {
    Hive.registerAdapter(ReceiptHiveModelAdapter());
  }

  // Open all three boxes concurrently instead of sequentially.
  final results = await Future.wait<Box<dynamic>>([
    Hive.openBox<dynamic>(appMetaBoxName),
    Hive.openBox<dynamic>(appSettingsBoxName),
    Hive.openBox<ReceiptHiveModel>(receiptsBoxName),
  ]);

  final metaBox = results[0];
  final settingsBox = results[1];
  final receiptsBox = results[2] as Box<ReceiptHiveModel>;

  final storedVersion = metaBox.get(schemaVersionKey) as int? ?? 0;
  if (storedVersion < currentSchemaVersion) {
    await metaBox.put(schemaVersionKey, currentSchemaVersion);
  }

  return HiveBootstrapResult(
    receiptsBox: receiptsBox,
    settingsBox: settingsBox,
    metaBox: metaBox,
  );
}

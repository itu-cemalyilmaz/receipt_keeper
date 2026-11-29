import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:receipt_keeper/data/storage/local_image_storage.dart';

void main() {
  late Directory tempRoot;
  late Directory appDocsDir;
  late Directory externalCacheDir;
  late LocalImageStorage storage;

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp(
      'receipt_img_storage_test',
    );
    appDocsDir = await Directory(p.join(tempRoot.path, 'docs')).create();
    externalCacheDir = await Directory(p.join(tempRoot.path, 'cache')).create();
    storage = LocalImageStorage(baseDirectoryProvider: () async => appDocsDir);
  });

  tearDown(() async {
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  test(
    'copies image from cache into managed receipt_images directory',
    () async {
      final cachedFile = File(p.join(externalCacheDir.path, 'picked.jpg'));
      await cachedFile.writeAsBytes([1, 2, 3, 4]);

      final persistedPath = await storage.persistImage(
        sourcePath: cachedFile.path,
        receiptId: 'rec-123',
      );

      expect(
        p.isWithin(p.join(appDocsDir.path, 'receipt_images'), persistedPath),
        isTrue,
      );
      expect(await storage.exists(persistedPath), isTrue);

      final secondPath = await storage.persistImage(
        sourcePath: persistedPath,
        receiptId: 'rec-123',
      );
      expect(secondPath, persistedPath);

      await storage.deleteImage(persistedPath);
      expect(await storage.exists(persistedPath), isFalse);
    },
  );

  test(
    'refuses to delete files outside managed receipt_images directory',
    () async {
      final outsideFile = File(
        p.join(externalCacheDir.path, 'do_not_delete.jpg'),
      );
      await outsideFile.writeAsBytes([9, 9, 9]);

      await storage.deleteImage(outsideFile.path);
      expect(await outsideFile.exists(), isTrue);
    },
  );

  test(
    'purgeOrphanedImages deletes unreferenced photos and preserves active ones',
    () async {
      final srcA = File(p.join(externalCacheDir.path, 'a.jpg'));
      final srcB = File(p.join(externalCacheDir.path, 'b.jpg'));
      final srcC = File(p.join(externalCacheDir.path, 'c.jpg'));
      await srcA.writeAsBytes([1]);
      await srcB.writeAsBytes([2]);
      await srcC.writeAsBytes([3]);

      final activePath = await storage.persistImage(
        sourcePath: srcA.path,
        receiptId: 'active-1',
      );
      final orphanPath1 = await storage.persistImage(
        sourcePath: srcB.path,
        receiptId: 'orphan-1',
      );
      final orphanPath2 = await storage.persistImage(
        sourcePath: srcC.path,
        receiptId: 'orphan-2',
      );

      final purgedCount = await storage.purgeOrphanedImages({activePath});

      expect(purgedCount, 2);
      expect(await storage.exists(activePath), isTrue);
      expect(await storage.exists(orphanPath1), isFalse);
      expect(await storage.exists(orphanPath2), isFalse);
    },
  );

  test('purgeOrphanedImages returns 0 when directory is empty', () async {
    final purgedCount = await storage.purgeOrphanedImages(const {});
    expect(purgedCount, 0);
  });

  test('throws FileSystemException when source image is missing', () async {
    await expectLater(
      () => storage.persistImage(
        sourcePath: p.join(externalCacheDir.path, 'missing.jpg'),
        receiptId: 'x',
      ),
      throwsA(isA<FileSystemException>()),
    );
  });
}

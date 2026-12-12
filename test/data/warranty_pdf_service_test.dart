import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:receipt_keeper/data/services/warranty_pdf_service.dart';
import 'package:receipt_keeper/domain/entities/receipt.dart';
import 'package:receipt_keeper/domain/entities/receipt_category.dart';

void main() {
  late Directory tempDir;
  late WarrantyPdfService service;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('warranty_pdf_test_');
    service = WarrantyPdfService(tempDirectoryProvider: () async => tempDir);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('sanitizeForBuiltInFont replaces Turkish-only glyphs cleanly', () {
    expect(
      WarrantyPdfService.sanitizeForBuiltInFont('Çamaşır Makinesi — İĞŞı₺'),
      'Çamasir Makinesi — IGSiTRY',
    );
  });

  test(
    'generates a valid A4 PDF with Turkish metadata and embedded image',
    () async {
      final sampleImg = img.Image(width: 80, height: 120);
      img.fill(sampleImg, color: img.ColorRgb8(240, 240, 240));
      final imgFile = File(p.join(tempDir.path, 'receipt.jpg'));
      await imgFile.writeAsBytes(img.encodeJpg(sampleImg));

      final receipt = Receipt(
        id: 'pdf-1',
        title: 'Çamaşır Makinesi',
        storeName: 'Arçelik Mağaza',
        category: ReceiptCategory.appliances,
        purchaseDate: DateTime(2025, 6, 10),
        warrantyMonths: 36,
        imagePath: imgFile.path,
        attachmentPaths: const ['/fake/e_arsiv.pdf'],
        amount: 24999.90,
        currency: 'TRY',
        serialNumber: 'ARC-99210',
        notes: 'Yetkili servis kurulumu yapıldı',
      );

      final pdfFile = await service.generateWarrantyPdf(receipt);

      expect(await pdfFile.exists(), isTrue);
      final bytes = await pdfFile.readAsBytes();
      expect(bytes.length, greaterThan(500));
      expect(ascii.decode(bytes.sublist(0, 5)), '%PDF-');
    },
  );
}

import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../domain/entities/receipt.dart';
import '../../domain/entities/warranty_status.dart';

/// Generates a clean, shareable A4 PDF warranty summary sheet (including
/// embedded receipt photo when present) off the UI isolate.
class WarrantyPdfService {
  WarrantyPdfService({Future<Directory> Function()? tempDirectoryProvider})
    : _tempDirectoryProvider = tempDirectoryProvider ?? getTemporaryDirectory;

  final Future<Directory> Function() _tempDirectoryProvider;

  /// Generates a PDF warranty sheet for [receipt] and writes it to a temporary
  /// file ready for system sharing.
  Future<File> generateWarrantyPdf(Receipt receipt) async {
    final tempDir = await _tempDirectoryProvider();
    if (!await tempDir.exists()) {
      await tempDir.create(recursive: true);
    }

    Uint8List? imageBytes;
    final imgPath = receipt.imagePath;
    if (imgPath != null && imgPath.isNotEmpty) {
      final file = File(imgPath);
      if (await file.exists()) {
        final ext = p.extension(imgPath).toLowerCase();
        if (ext == '.jpg' || ext == '.jpeg' || ext == '.png') {
          imageBytes = await file.readAsBytes();
        }
      }
    }

    final status = receipt.warrantyStatus();
    final pdfBytes = await Isolate.run(
      () => _buildPdfBytes(
        title: receipt.title,
        storeName: receipt.storeName,
        categoryKey: receipt.category.storageKey,
        purchaseDate: receipt.purchaseDate,
        warrantyMonths: receipt.warrantyMonths,
        expiryDate: status.expiryDate,
        daysRemaining: status.daysRemaining,
        state: status.state,
        amount: receipt.amount,
        currency: receipt.currency,
        serialNumber: receipt.serialNumber,
        notes: receipt.notes,
        attachmentCount: receipt.attachmentPaths.length,
        imageBytes: imageBytes,
      ),
    );

    final safeName = receipt.title
        .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final fileName = 'warranty_${safeName.isEmpty ? receipt.id : safeName}.pdf';
    final outFile = File(p.join(tempDir.path, fileName));
    await outFile.writeAsBytes(pdfBytes, flush: true);
    return outFile;
  }

  /// Sanitizes characters outside Latin-1 so built-in PDF Helvetica renders
  /// Turkish strings cleanly without throwing font encoding errors.
  static String sanitizeForBuiltInFont(String input) {
    return input
        .replaceAll('İ', 'I')
        .replaceAll('ı', 'i')
        .replaceAll('Ğ', 'G')
        .replaceAll('ğ', 'g')
        .replaceAll('Ş', 'S')
        .replaceAll('ş', 's')
        .replaceAll('₺', 'TRY');
  }
}

Future<Uint8List> _buildPdfBytes({
  required String title,
  required String? storeName,
  required String categoryKey,
  required DateTime purchaseDate,
  required int warrantyMonths,
  required DateTime expiryDate,
  required int daysRemaining,
  required WarrantyState state,
  required double? amount,
  required String currency,
  required String? serialNumber,
  required String? notes,
  required int attachmentCount,
  required Uint8List? imageBytes,
}) async {
  String clean(String s) => WarrantyPdfService.sanitizeForBuiltInFont(s);

  final doc = pw.Document(
    title: clean('$title — Warranty Record'),
    author: 'Receipt Keeper',
  );

  final dateFmt = DateFormat('yyyy-MM-dd');
  final teal = PdfColor.fromHex('#0F766E');
  final lightBg = PdfColor.fromHex('#F0FDFA');
  final borderGray = PdfColor.fromHex('#CBD5E1');
  final statusColor = switch (state) {
    WarrantyState.expired => PdfColor.fromHex('#B91C1C'),
    WarrantyState.expiringSoon => PdfColor.fromHex('#C2410C'),
    WarrantyState.active => PdfColor.fromHex('#15803D'),
  };
  final statusText = switch (state) {
    WarrantyState.expired => 'WARRANTY EXPIRED',
    WarrantyState.expiringSoon =>
      daysRemaining == 0
          ? 'EXPIRES TODAY'
          : 'EXPIRING SOON ($daysRemaining days left)',
    WarrantyState.active => 'ACTIVE ($daysRemaining days left)',
  };

  pw.MemoryImage? receiptPhoto;
  if (imageBytes != null && imageBytes.isNotEmpty) {
    try {
      receiptPhoto = pw.MemoryImage(imageBytes);
    } catch (_) {
      receiptPhoto = null;
    }
  }

  final rows = <(String, String)>[
    ('Product', clean(title)),
    if (storeName != null && storeName.isNotEmpty)
      ('Store / Merchant', clean(storeName)),
    ('Category', clean(categoryKey.toUpperCase())),
    ('Purchase Date', dateFmt.format(purchaseDate)),
    ('Warranty Duration', '$warrantyMonths months'),
    ('Warranty Expiry', dateFmt.format(expiryDate)),
    if (amount != null) ('Amount', '${amount.toStringAsFixed(2)} $currency'),
    if (serialNumber != null && serialNumber.isNotEmpty)
      ('Serial / Invoice No.', clean(serialNumber)),
    if (attachmentCount > 0) ('Extra Attachments', '$attachmentCount file(s)'),
    if (notes != null && notes.isNotEmpty) ('Notes', clean(notes)),
  ];

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      build: (_) => [
        pw.Container(
          padding: const pw.EdgeInsets.all(18),
          decoration: pw.BoxDecoration(
            color: teal,
            borderRadius: pw.BorderRadius.circular(8),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'RECEIPT KEEPER',
                    style: pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 10,
                      letterSpacing: 1.4,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    clean(title),
                    style: pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 20,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: pw.BoxDecoration(
                  color: PdfColors.white,
                  borderRadius: pw.BorderRadius.circular(6),
                ),
                child: pw.Text(
                  statusText,
                  style: pw.TextStyle(
                    color: statusColor,
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 18),
        pw.Table(
          border: pw.TableBorder.all(color: borderGray, width: 0.6),
          columnWidths: const {
            0: pw.FlexColumnWidth(1.3),
            1: pw.FlexColumnWidth(2.7),
          },
          children: [
            for (final (label, value) in rows)
              pw.TableRow(
                children: [
                  pw.Container(
                    color: lightBg,
                    padding: const pw.EdgeInsets.all(8),
                    child: pw.Text(
                      label,
                      style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 10,
                      ),
                    ),
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(8),
                    child: pw.Text(
                      value,
                      style: const pw.TextStyle(fontSize: 10),
                    ),
                  ),
                ],
              ),
          ],
        ),
        if (receiptPhoto != null) ...[
          pw.SizedBox(height: 20),
          pw.Text(
            'Attached Receipt Image',
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12),
          ),
          pw.SizedBox(height: 8),
          pw.Center(
            child: pw.Container(
              constraints: const pw.BoxConstraints(maxHeight: 380),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: borderGray),
              ),
              child: pw.Image(receiptPhoto, fit: pw.BoxFit.contain),
            ),
          ),
        ],
        pw.SizedBox(height: 18),
        pw.Text(
          'Generated offline by Receipt Keeper on ${dateFmt.format(DateTime.now())}',
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
        ),
      ],
    ),
  );

  return doc.save();
}

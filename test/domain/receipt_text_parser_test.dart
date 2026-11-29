import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:receipt_keeper/application/ocr/receipt_ocr_pipeline.dart';
import 'package:receipt_keeper/domain/entities/ocr_document.dart';
import 'package:receipt_keeper/domain/repositories/ocr_engine.dart';
import 'package:receipt_keeper/domain/services/receipt_text_parser.dart';

class _MockOcrEngine extends Mock implements OcrEngine {}

void main() {
  final refDate = DateTime(2026, 11, 30);

  group('ReceiptTextParser', () {
    test('returns empty extraction gracefully for blank documents', () {
      final parsed = ReceiptTextParser.parse(
        OcrDocument.fromRawText('   \n\n  '),
        referenceDate: refDate,
      );
      expect(parsed.hasAnyExtraction, isFalse);
      expect(parsed.reconstructedText, isEmpty);
    });

    test(
      'normalizes OCR typos in dates and amounts on noisy thermal receipts',
      () {
        final doc = OcrDocument.fromRawText('''
TEKNOSA IC VE DIS TICARET A.S.
TARIH: 1S.O3.2O25
ARA TOPLAM 1.041,58 TL
TOPKDV 208,32 TL
GENEL TOPLAM 1.249,9O TL
2 YIL RESMI DISTRIBUTOR GARANTISI
SERI NO: TKN-2025-8841
''');

        final parsed = ReceiptTextParser.parse(doc, referenceDate: refDate);

        expect(parsed.storeName?.value, 'TEKNOSA IC VE DIS TICARET A.S.');
        expect(parsed.purchaseDate?.value, DateTime(2025, 3, 15));
        expect(parsed.amount?.value, closeTo(1249.90, 0.01));
        expect(parsed.currency?.value, 'TRY');
        expect(parsed.warrantyMonths?.value, 24);
        expect(parsed.serialNumber?.value, 'TKN-2025-8841');
      },
    );

    test(
      'parses English receipts with named months, USD currency, and warranty',
      () {
        final doc = OcrDocument.fromRawText('''
BEST BUY ELECTRONICS INC.
1234 Main Street, Seattle, WA
Date: Nov 12, 2025
Subtotal \$1,199.00
Sales Tax \$119.90
GRAND TOTAL \$1,318.90
1 Year Limited Warranty Included
Invoice #: BB-7741209
''');

        final parsed = ReceiptTextParser.parse(doc, referenceDate: refDate);

        expect(parsed.storeName?.value, 'BEST BUY ELECTRONICS INC.');
        expect(parsed.purchaseDate?.value, DateTime(2025, 11, 12));
        expect(parsed.amount?.value, closeTo(1318.90, 0.01));
        expect(parsed.currency?.value, 'USD');
        expect(parsed.warrantyMonths?.value, 12);
        expect(parsed.serialNumber?.value, 'BB-7741209');
      },
    );

    test('rejects invalid calendar dates like Feb 30 and future dates', () {
      final doc = OcrDocument.fromRawText('''
ACME ELECTRONICS
Date: 30.02.2025
Valid Until: 15.05.2029
TOTAL \$99.00
''');
      final parsed = ReceiptTextParser.parse(doc, referenceDate: refDate);
      expect(parsed.purchaseDate, isNull);
    });

    test('prefers purchase date over warranty expiry date distractor', () {
      final doc = OcrDocument.fromRawText('''
SYNOLOGY STORE
Purchase Date: 10.01.2025
Valid Until: 10.01.2028
TOTAL \$599.99
''');
      final parsed = ReceiptTextParser.parse(doc, referenceDate: refDate);
      expect(parsed.purchaseDate?.value, DateTime(2025, 1, 10));
    });

    test(
      'extracts explicit SATICI / VENDOR merchant labels with high confidence',
      () {
        final doc = OcrDocument.fromRawText('''
E-ARSIV FATURA
SATICI: HEPSIBURADA A.S.
TARIH: 12.04.2025
GENEL TOPLAM 950,00 TL
''');
        final parsed = ReceiptTextParser.parse(doc, referenceDate: refDate);
        expect(parsed.storeName?.value, 'HEPSIBURADA A.S.');
        expect(parsed.storeName?.confidence, greaterThanOrEqualTo(0.9));
      },
    );

    test('detects EUR and GBP currency symbols and ISO codes accurately', () {
      final eurDoc = OcrDocument.fromRawText(
        'SATURN GMBH\nDate: 10.05.2025\nTOTAL €249.50',
      );
      final gbpDoc = OcrDocument.fromRawText(
        'CURRYS LTD\nDate: 10/05/2025\nTOTAL DUE £199.00',
      );

      final eur = ReceiptTextParser.parse(eurDoc, referenceDate: refDate);
      final gbp = ReceiptTextParser.parse(gbpDoc, referenceDate: refDate);

      expect(eur.currency?.value, 'EUR');
      expect(eur.amount?.value, closeTo(249.50, 0.01));
      expect(gbp.currency?.value, 'GBP');
      expect(gbp.purchaseDate?.value, DateTime(2025, 5, 10));
    });

    test(
      'normalizeNumericToken replaces common thermal printer letter confusions',
      () {
        expect(
          ReceiptTextParser.normalizeNumericToken('1S.O3.2O2l'),
          '15.03.2021',
        );
        expect(ReceiptTextParser.normalizeNumericToken('B9,I0'), '89,10');
      },
    );

    test(
      'parses spatial two-column receipt via background Isolate pipeline',
      () async {
        final engine = _MockOcrEngine();
        when(() => engine.recognizeDocument('/fake/receipt.jpg')).thenAnswer(
          (_) async => const OcrDocument(
            rawText: 'MEDIAMARKT\nTOPLAM\nKDV\n8.999,00 TL\n1.499,83 TL',
            lines: [
              OcrLine(
                text: 'MEDIAMARKT TURKEY',
                boundingBox: OcrBoundingBox(
                  left: 50,
                  top: 10,
                  right: 300,
                  bottom: 38,
                ),
              ),
              OcrLine(
                text: 'TARIH: 24 Kasım 2025',
                boundingBox: OcrBoundingBox(
                  left: 20,
                  top: 60,
                  right: 240,
                  bottom: 84,
                ),
              ),
              OcrLine(
                text: 'KDV',
                boundingBox: OcrBoundingBox(
                  left: 20,
                  top: 120,
                  right: 90,
                  bottom: 144,
                ),
              ),
              OcrLine(
                text: 'GENEL TOPLAM',
                boundingBox: OcrBoundingBox(
                  left: 20,
                  top: 155,
                  right: 170,
                  bottom: 180,
                ),
              ),
              OcrLine(
                text: '1.499,83 TL',
                boundingBox: OcrBoundingBox(
                  left: 290,
                  top: 122,
                  right: 420,
                  bottom: 145,
                ),
              ),
              OcrLine(
                text: '8.999,00 TL',
                boundingBox: OcrBoundingBox(
                  left: 290,
                  top: 157,
                  right: 420,
                  bottom: 182,
                ),
              ),
            ],
          ),
        );

        final pipeline = ReceiptOcrPipeline(engine);
        final parsed = await pipeline.scanAndParse(
          '/fake/receipt.jpg',
          useIsolate: true,
        );

        expect(parsed.storeName?.value, 'MEDIAMARKT TURKEY');
        expect(parsed.purchaseDate?.value, DateTime(2025, 11, 24));
        expect(parsed.amount?.value, closeTo(8999.00, 0.01));
        expect(parsed.currency?.value, 'TRY');
      },
    );
  });
}

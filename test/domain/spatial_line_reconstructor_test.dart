import 'package:flutter_test/flutter_test.dart';
import 'package:receipt_keeper/domain/entities/ocr_document.dart';
import 'package:receipt_keeper/domain/services/spatial_line_reconstructor.dart';

void main() {
  group('SpatialLineReconstructor', () {
    test(
      'merges scrambled two-column thermal receipt blocks into logical rows',
      () {
        // Simulates ML Kit emitting the left column as block 1 and the right
        // column prices as block 2.
        const document = OcrDocument(
          rawText:
              'TEKNOSA\nARA TOPLAM\nKDV %20\nGENEL TOPLAM\n3.541,67 TL\n708,33 TL\n4.250,00 TL',
          lines: [
            OcrLine(
              text: 'TEKNOSA',
              boundingBox: OcrBoundingBox(
                left: 120,
                top: 20,
                right: 320,
                bottom: 50,
              ),
            ),
            // Left column block
            OcrLine(
              text: 'ARA TOPLAM',
              boundingBox: OcrBoundingBox(
                left: 20,
                top: 100,
                right: 170,
                bottom: 124,
              ),
            ),
            OcrLine(
              text: 'KDV %20',
              boundingBox: OcrBoundingBox(
                left: 20,
                top: 136,
                right: 130,
                bottom: 160,
              ),
            ),
            OcrLine(
              text: 'GENEL TOPLAM',
              boundingBox: OcrBoundingBox(
                left: 20,
                top: 172,
                right: 190,
                bottom: 198,
              ),
            ),
            // Right column block (slightly tilted vertically by 3-4 px)
            OcrLine(
              text: '3.541,67 TL',
              boundingBox: OcrBoundingBox(
                left: 300,
                top: 103,
                right: 440,
                bottom: 127,
              ),
            ),
            OcrLine(
              text: '708,33 TL',
              boundingBox: OcrBoundingBox(
                left: 315,
                top: 139,
                right: 440,
                bottom: 162,
              ),
            ),
            OcrLine(
              text: '4.250,00 TL',
              boundingBox: OcrBoundingBox(
                left: 300,
                top: 175,
                right: 440,
                bottom: 201,
              ),
            ),
          ],
        );

        final rows = SpatialLineReconstructor.reconstructLines(document);

        expect(rows, [
          'TEKNOSA',
          'ARA TOPLAM  3.541,67 TL',
          'KDV %20  708,33 TL',
          'GENEL TOPLAM  4.250,00 TL',
        ]);
      },
    );

    test('falls back cleanly when bounding boxes are unavailable', () {
      final doc = OcrDocument.fromRawText(
        '  APPLE STORE  \n\nTotal   \$999.00\n',
      );
      final rows = SpatialLineReconstructor.reconstructLines(doc);
      expect(rows, ['APPLE STORE', 'Total \$999.00']);
    });
  });
}

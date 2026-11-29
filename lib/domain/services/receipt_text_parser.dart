import 'dart:math' as math;

import '../entities/ocr_document.dart';
import '../entities/parsed_receipt.dart';
import 'spatial_line_reconstructor.dart';

/// Deterministic, 100% offline multi-locale (TR / EN) receipt text parser.
///
/// Designed to run either synchronously in unit tests or offloaded to a
/// background Dart `Isolate` in production without touching Flutter or cloud
/// services.
abstract final class ReceiptTextParser {
  static const Map<String, int> _monthLookup = {
    // Turkish full & abbreviated
    'ocak': 1, 'oca': 1,
    'subat': 2, 'sub': 2,
    'mart': 3, 'mar': 3,
    'nisan': 4, 'nis': 4,
    'mayis': 5, 'may': 5,
    'haziran': 6, 'haz': 6,
    'temmuz': 7, 'tem': 7,
    'agustos': 8, 'agu': 8,
    'eylul': 9, 'eyl': 9,
    'ekim': 10, 'eki': 10,
    'kasim': 11, 'kas': 11,
    'aralik': 12, 'ara': 12,
    // English full & abbreviated
    'january': 1, 'jan': 1,
    'february': 2, 'feb': 2,
    'march': 3,
    'april': 4, 'apr': 4,
    'june': 6, 'jun': 6,
    'july': 7, 'jul': 7,
    'august': 8, 'aug': 8,
    'september': 9, 'sep': 9, 'sept': 9,
    'october': 10, 'oct': 10,
    'november': 11, 'nov': 11,
    'december': 12, 'dec': 12,
  };

  /// Parses an [OcrDocument] into structured receipt fields with confidence
  /// scores and timing telemetry.
  static ParsedReceipt parse(OcrDocument document, {DateTime? referenceDate}) {
    final stopwatch = Stopwatch()..start();
    final refDate = referenceDate ?? DateTime.now();

    final lines = SpatialLineReconstructor.reconstructLines(document);
    final reconstructedText = lines.join('\n');

    final storeName = _extractMerchant(lines);
    final purchaseDate = _extractDate(lines, refDate);
    final (amount, currency) = _extractAmountAndCurrency(lines);
    final warrantyMonths = _extractWarrantyMonths(lines);
    final serialNumber = _extractSerialNumber(lines);

    stopwatch.stop();
    return ParsedReceipt(
      reconstructedText: reconstructedText,
      parseDuration: stopwatch.elapsed,
      storeName: storeName,
      purchaseDate: purchaseDate,
      amount: amount,
      currency: currency,
      warrantyMonths: warrantyMonths,
      serialNumber: serialNumber,
    );
  }

  /// Normalizes common thermal-printer OCR confusions within numeric spans
  /// (e.g., `O` -> `0`, `l`/`I` -> `1`, `S` -> `5`).
  static String normalizeNumericToken(String token) {
    return token
        .replaceAll('O', '0')
        .replaceAll('o', '0')
        .replaceAll('l', '1')
        .replaceAll('I', '1')
        .replaceAll('|', '1')
        .replaceAll('S', '5')
        .replaceAll('s', '5')
        .replaceAll('B', '8');
  }

  static String _asciiLower(String input) {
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
        .toLowerCase();
  }

  // ---------------------------------------------------------------------------
  // 1. Date Extraction
  // ---------------------------------------------------------------------------

  static ExtractedField<DateTime>? _extractDate(
    List<String> lines,
    DateTime referenceDate,
  ) {
    final maxAllowedDate = DateTime(
      referenceDate.year,
      referenceDate.month,
      referenceDate.day + 2,
    );

    final numericDmy = RegExp(
      r'(?<![0-9A-Za-z])([0-3OolI][0-9OolISsB])[\./\-]([0-3OolI][0-9OolISsB])[\./\-](2[0OolI][0-9OolISsB]{2}|[0-9OolISsB]{2})(?![0-9])',
    );
    final numericYmd = RegExp(
      r'(?<![0-9])(2[0OolI][0-9OolISsB]{2})[\./\-]([0-1OolI][0-9OolISsB])[\./\-]([0-3OolI][0-9OolISsB])(?![0-9])',
    );
    final docCurrency = _detectCurrency(lines.join(' '));
    final namedDayFirst = RegExp(
      r'\b([0-3]?[0-9])\s+([a-zA-ZçğıöşüÇĞİÖŞÜ]{3,12})\.?\s+(20\d{2})\b',
    );
    final namedMonthFirst = RegExp(
      r'\b([a-zA-Z]{3,12})\.?\s+([0-3]?[0-9]),?\s+(20\d{2})\b',
    );

    final positiveKeywords = [
      'tarih',
      'date',
      'fatura tar',
      'islem tar',
      'satis tar',
      'belge tar',
      'duzenleme',
      'order date',
      'purchased',
    ];
    final negativeKeywords = [
      'son kullanma',
      'vade',
      'expiry',
      'exp date',
      'garanti bitis',
      'valid until',
      'due date',
    ];

    ExtractedField<DateTime>? best;
    var bestScore = -1.0;

    void consider(DateTime? dt, int lineIndex, String line, double bonus) {
      if (dt == null) return;
      if (dt.year < 2005 || dt.isAfter(maxAllowedDate)) return;

      final norm = _asciiLower(line);
      var score = 0.62 + bonus;
      if (positiveKeywords.any(norm.contains)) score += 0.28;
      if (negativeKeywords.any(norm.contains)) score -= 0.40;
      if (lineIndex < 12) score += 0.05;

      final confidence = score.clamp(0.10, 0.99);
      if (score > bestScore) {
        bestScore = score;
        best = ExtractedField<DateTime>(
          value: dt,
          confidence: confidence,
          sourceLine: line,
        );
      }
    }

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];

      for (final match in numericYmd.allMatches(line)) {
        final y = int.tryParse(normalizeNumericToken(match.group(1)!));
        final m = int.tryParse(normalizeNumericToken(match.group(2)!));
        final d = int.tryParse(normalizeNumericToken(match.group(3)!));
        consider(_safeDate(y, m, d), i, line, 0.04);
      }

      for (final match in numericDmy.allMatches(line)) {
        final rawA = int.tryParse(normalizeNumericToken(match.group(1)!));
        final rawB = int.tryParse(normalizeNumericToken(match.group(2)!));
        final rawYear = int.tryParse(normalizeNumericToken(match.group(3)!));
        if (rawA == null || rawB == null || rawYear == null) continue;
        final year = rawYear < 100 ? 2000 + rawYear : rawYear;

        // Disambiguate DD/MM/YYYY vs US MM/DD/YYYY.
        DateTime? parsed;
        if (rawA > 12 && rawB <= 12) {
          parsed = _safeDate(year, rawB, rawA);
        } else if (rawB > 12 && rawA <= 12) {
          parsed = _safeDate(year, rawA, rawB);
        } else {
          // Prefer DD.MM.YYYY by default; treat MM/DD/YYYY only for US USD receipts.
          final isSlash = match.group(0)!.contains('/');
          final looksUs = isSlash && docCurrency == 'USD';
          parsed = looksUs
              ? _safeDate(year, rawA, rawB)
              : _safeDate(year, rawB, rawA);
        }
        consider(parsed, i, line, 0.0);
      }

      for (final match in namedDayFirst.allMatches(line)) {
        final d = int.tryParse(match.group(1)!);
        final month = _monthLookup[_asciiLower(match.group(2)!)];
        final y = int.tryParse(match.group(3)!);
        consider(_safeDate(y, month, d), i, line, 0.06);
      }

      for (final match in namedMonthFirst.allMatches(line)) {
        final month = _monthLookup[_asciiLower(match.group(1)!)];
        final d = int.tryParse(match.group(2)!);
        final y = int.tryParse(match.group(3)!);
        consider(_safeDate(y, month, d), i, line, 0.06);
      }
    }

    return best;
  }

  static DateTime? _safeDate(int? year, int? month, int? day) {
    if (year == null || month == null || day == null) return null;
    if (month < 1 || month > 12 || day < 1 || day > 31) return null;
    final dt = DateTime(year, month, day);
    if (dt.year != year || dt.month != month || dt.day != day) return null;
    return dt;
  }

  // ---------------------------------------------------------------------------
  // 2. Total Amount & Currency Extraction
  // ---------------------------------------------------------------------------

  static (ExtractedField<double>?, ExtractedField<String>?)
  _extractAmountAndCurrency(List<String> lines) {
    final fullNorm = _asciiLower(lines.join(' '));
    final inferredDocumentCurrency = _detectCurrency(fullNorm);

    final strongTotalKeywords = [
      'genel toplam',
      'odenecek tutar',
      'odenecek',
      'grand total',
      'amount due',
      'balance due',
      'total due',
      'net total',
      'toplam tutar',
      'order total',
      'invoice total',
      'vergi dahil toplam',
    ];
    final mediumTotalKeywords = [
      'toplam',
      'total',
      'kredi karti',
      'credit card',
      'visa',
      'mastercard',
      'nakit',
      'cash',
      'odeme',
    ];
    final negativeKeywords = [
      'topkdv',
      'kdv',
      'ara toplam',
      'subtotal',
      'sub-total',
      'sub total',
      'tax',
      'vat',
      'indirim',
      'discount',
      'iskonto',
      'para ustu',
      'change',
      'birim fiyat',
      'unit price',
      'vkn',
      'tckn',
      'mersis',
      'tel',
      'fax',
      'fis no',
      'fatura no',
      'z no',
      'eku',
      'barkod',
      'barcode',
      'tarih',
      'date',
      'saat',
      'time',
      'garanti',
      'warranty',
      'taksit',
    ];

    final amountRegex = RegExp(
      r'(?:[\$€£₺]\s*)?([0-9OolISsB]{1,3}(?:[\.,][0-9OolISsB]{3})*[\.,][0-9OolISsB]{2}|[0-9OolISsB]+[\.,][0-9OolISsB]{2})(?:\s*(?:TL|TRY|USD|EUR|GBP|₺|\$|€|£))?',
      caseSensitive: false,
    );

    _AmountCandidate? best;

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final norm = _asciiLower(line);
      final prevNorm = i > 0 ? _asciiLower(lines[i - 1]) : '';

      final hasStrong = strongTotalKeywords.any(norm.contains);
      final hasMedium = !hasStrong && mediumTotalKeywords.any(norm.contains);
      final prevHasStrong =
          !hasStrong &&
          !hasMedium &&
          strongTotalKeywords.any(prevNorm.contains) &&
          !amountRegex.hasMatch(lines[i - 1]);
      final prevHasMedium =
          !hasStrong &&
          !hasMedium &&
          !prevHasStrong &&
          mediumTotalKeywords.any(prevNorm.contains) &&
          !amountRegex.hasMatch(lines[i - 1]);

      final hasNegative = negativeKeywords.any(norm.contains);
      final lineCurrency = _detectCurrency(line);

      for (final match in amountRegex.allMatches(line)) {
        final rawNum = match.group(1)!;
        // Skip date-like substrings (e.g. 15.03.2025 matching 15.03)
        final matchEnd = match.end;
        if (matchEnd < line.length &&
            (line[matchEnd] == '.' || line[matchEnd] == '/')) {
          continue;
        }
        final matchStart = match.start;
        if (matchStart > 0 &&
            (line[matchStart - 1] == '.' ||
                line[matchStart - 1] == '/' ||
                line[matchStart - 1] == ':')) {
          continue;
        }

        final parsed = _parseDecimalAmount(rawNum);
        if (parsed == null || parsed <= 0 || parsed > 10000000) continue;

        var score = 0.25;
        if (hasStrong) {
          score += 0.58;
        } else if (prevHasStrong) {
          score += 0.48;
        } else if (hasMedium) {
          score += 0.38;
        } else if (prevHasMedium) {
          score += 0.30;
        }

        if (lineCurrency != null) score += 0.14;
        if (hasNegative && !hasStrong) score -= 0.45;
        // Favor bottom-half rows slightly where totals reside.
        if (lines.length > 3 && i >= lines.length * 0.45) score += 0.06;

        final candidate = _AmountCandidate(
          amount: parsed,
          currency: lineCurrency ?? inferredDocumentCurrency ?? 'TRY',
          currencyExplicit: lineCurrency != null,
          score: score,
          lineIndex: i,
          sourceLine: line,
        );

        if (best == null ||
            candidate.score > best.score + 0.02 ||
            ((candidate.score - best.score).abs() <= 0.02 &&
                candidate.amount > best.amount)) {
          best = candidate;
        }
      }
    }

    if (best == null || best.score < 0.35) {
      return (null, null);
    }

    final amountConfidence = best.score.clamp(0.35, 0.99);
    final currencyConfidence = best.currencyExplicit
        ? math.min(0.98, amountConfidence + 0.05)
        : 0.72;

    return (
      ExtractedField<double>(
        value: best.amount,
        confidence: amountConfidence,
        sourceLine: best.sourceLine,
      ),
      ExtractedField<String>(
        value: best.currency,
        confidence: currencyConfidence,
        sourceLine: best.sourceLine,
      ),
    );
  }

  static double? _parseDecimalAmount(String raw) {
    final cleaned = normalizeNumericToken(raw).replaceAll(' ', '');
    final lastDot = cleaned.lastIndexOf('.');
    final lastComma = cleaned.lastIndexOf(',');

    if (lastDot == -1 && lastComma == -1) {
      return double.tryParse(cleaned);
    }

    // Determine decimal separator by rightmost separator position.
    if (lastComma > lastDot) {
      // European / Turkish style: 12.499,90 -> 12499.90
      final normalized = cleaned.replaceAll('.', '').replaceAll(',', '.');
      return double.tryParse(normalized);
    } else {
      // US / UK style: 12,499.90 -> 12499.90
      final normalized = cleaned.replaceAll(',', '');
      return double.tryParse(normalized);
    }
  }

  static String? _detectCurrency(String text) {
    if (text.contains('₺') ||
        RegExp(r'\b(TL|TRY)\b', caseSensitive: false).hasMatch(text)) {
      return 'TRY';
    }
    if (text.contains('€') ||
        RegExp(r'\bEUR\b', caseSensitive: false).hasMatch(text)) {
      return 'EUR';
    }
    if (text.contains('£') ||
        RegExp(r'\bGBP\b', caseSensitive: false).hasMatch(text)) {
      return 'GBP';
    }
    if (text.contains(r'$') ||
        RegExp(r'\bUSD\b', caseSensitive: false).hasMatch(text)) {
      return 'USD';
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // 3. Merchant / Store Extraction
  // ---------------------------------------------------------------------------

  static ExtractedField<String>? _extractMerchant(List<String> lines) {
    if (lines.isEmpty) return null;

    // First check explicit merchant labels anywhere in the header block.
    final explicitLabel = RegExp(
      r'^(?:SATICI|MAGAZA|MAĞAZA|STORE|MERCHANT|VENDOR|FIRMA|FİRMA)\s*[:\-]\s*(.+)$',
      caseSensitive: false,
    );
    for (var i = 0; i < math.min(lines.length, 10); i++) {
      final match = explicitLabel.firstMatch(lines[i]);
      if (match != null) {
        final value = _cleanMerchantName(match.group(1)!);
        if (value.length >= 2) {
          return ExtractedField<String>(
            value: value,
            confidence: 0.94,
            sourceLine: lines[i],
          );
        }
      }
    }

    final excludedTokens = [
      'e-arsiv',
      'e-fatura',
      'earsiv',
      'fatura',
      'invoice',
      'tax invoice',
      'sales receipt',
      'receipt',
      'bilgi fisi',
      'mali degeri',
      'tesekkur',
      'hosgeldiniz',
      'welcome',
      'vkn',
      'tckn',
      'v.d.',
      'vergi dairesi',
      'mersis',
      'sicil',
      'tarih',
      'date',
      'saat',
      'time',
      'tel:',
      'phone',
      'fax',
      'www.',
      'http',
      '@',
      'mah.',
      'mahallesi',
      'cad.',
      'caddesi',
      'sok.',
      'sokak',
      'bulvari',
      'kat:',
      'no:',
      'apt',
      'street',
      'ave',
      'blvd',
      'road',
      'order #',
      'fis no',
      'belge no',
      'toplam',
      'total',
      'kdv',
    ];

    final companyBoostTokens = [
      'a.s',
      'ltd',
      'sti',
      'inc',
      'llc',
      'gmbh',
      'store',
      'market',
      'teknoloji',
      'elektronik',
      'ticaret',
      'bilgisayar',
    ];

    ExtractedField<String>? best;
    var bestScore = -1.0;

    final scanLimit = math.min(lines.length, 8);
    for (var i = 0; i < scanLimit; i++) {
      final rawLine = lines[i].trim();
      final norm = _asciiLower(rawLine);

      if (rawLine.length < 2 || rawLine.length > 65) continue;
      if (excludedTokens.any(norm.contains)) continue;
      if (RegExp(r'\btel\b').hasMatch(norm)) continue;

      final letterCount = RegExp(
        r'[A-Za-zÇĞİÖŞÜçğıöşü]',
      ).allMatches(rawLine).length;
      final digitCount = RegExp(r'\d').allMatches(rawLine).length;
      if (letterCount < 2 || digitCount > letterCount) continue;

      var score = 0.78 - (i * 0.08);
      if (companyBoostTokens.any(norm.contains)) score += 0.14;
      if (rawLine == rawLine.toUpperCase() && letterCount >= 3) score += 0.08;
      if (digitCount == 0) score += 0.05;

      if (score > bestScore) {
        bestScore = score;
        best = ExtractedField<String>(
          value: _cleanMerchantName(rawLine),
          confidence: score.clamp(0.45, 0.95),
          sourceLine: rawLine,
        );
      }
    }

    return best;
  }

  static String _cleanMerchantName(String raw) {
    return raw
        .replaceAll(RegExp(r'^[\*\-\=\s]+|[\*\-\=\s]+$'), '')
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .trim();
  }

  // ---------------------------------------------------------------------------
  // 4. Warranty Period Extraction
  // ---------------------------------------------------------------------------

  static ExtractedField<int>? _extractWarrantyMonths(List<String> lines) {
    final beforeKeyword = RegExp(
      r'\b(\d{1,2})\s*(yil|yillik|year|years|yr|yrs|ay|aylik|month|months|mo)\b[^.\n]{0,24}\b(garanti[a-z]*|warranty)\b',
      caseSensitive: false,
    );
    final afterKeyword = RegExp(
      r'\b(garanti[a-z]*|warranty)\b[^0-9\n]{0,24}\b(\d{1,2})\s*(yil|yillik|year|years|yr|yrs|ay|aylik|month|months|mo)\b',
      caseSensitive: false,
    );

    for (final line in lines) {
      final norm = _asciiLower(line);
      if (!norm.contains('garanti') && !norm.contains('warranty')) continue;

      final matchBefore = beforeKeyword.firstMatch(norm);
      if (matchBefore != null) {
        final count = int.tryParse(matchBefore.group(1)!);
        final unit = matchBefore.group(2)!;
        final months = _toWarrantyMonths(count, unit);
        if (months != null) {
          return ExtractedField<int>(
            value: months,
            confidence: 0.92,
            sourceLine: line,
          );
        }
      }

      final matchAfter = afterKeyword.firstMatch(norm);
      if (matchAfter != null) {
        final count = int.tryParse(matchAfter.group(2)!);
        final unit = matchAfter.group(3)!;
        final months = _toWarrantyMonths(count, unit);
        if (months != null) {
          return ExtractedField<int>(
            value: months,
            confidence: 0.90,
            sourceLine: line,
          );
        }
      }
    }

    return null;
  }

  static int? _toWarrantyMonths(int? count, String unit) {
    if (count == null || count <= 0) return null;
    final isYear = unit.startsWith('y');
    final months = isYear ? count * 12 : count;
    if (months < 1 || months > 120) return null;
    return months.clamp(1, 60);
  }

  // ---------------------------------------------------------------------------
  // 5. Serial / Invoice Number Extraction
  // ---------------------------------------------------------------------------

  static ExtractedField<String>? _extractSerialNumber(List<String> lines) {
    final serialPattern = RegExp(
      r'\b(?:SERI\s*NO|SERİ\s*NO|SERIAL\s*(?:NO|NUMBER|#)?|S\/N|IMEI|FATURA\s*NO|INVOICE\s*(?:NO|NUMBER|#)|BELGE\s*NO|FIS\s*NO|FİŞ\s*NO|ORDER\s*(?:NO|#)|SIPARIS\s*NO|SİPARİŞ\s*NO)\s*[:#\-]?\s*([A-Z0-9][A-Z0-9\-/]{3,24})\b',
      caseSensitive: false,
    );

    ExtractedField<String>? best;
    var bestPriority = -1;

    for (final line in lines) {
      final match = serialPattern.firstMatch(line);
      if (match == null) continue;
      final token = match.group(1)!.trim();
      // Must contain at least one digit to avoid matching plain words.
      if (!RegExp(r'\d').hasMatch(token)) continue;

      final norm = _asciiLower(line);
      final priority =
          (norm.contains('seri') ||
              norm.contains('serial') ||
              norm.contains('s/n') ||
              norm.contains('imei'))
          ? 2
          : 1;

      if (priority > bestPriority) {
        bestPriority = priority;
        best = ExtractedField<String>(
          value: token.toUpperCase(),
          confidence: priority == 2 ? 0.93 : 0.86,
          sourceLine: line,
        );
      }
    }

    return best;
  }
}

class _AmountCandidate {
  const _AmountCandidate({
    required this.amount,
    required this.currency,
    required this.currencyExplicit,
    required this.score,
    required this.lineIndex,
    required this.sourceLine,
  });

  final double amount;
  final String currency;
  final bool currencyExplicit;
  final double score;
  final int lineIndex;
  final String sourceLine;
}

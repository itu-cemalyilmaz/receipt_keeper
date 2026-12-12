import 'dart:math' as math;

import '../entities/ocr_document.dart';
import '../entities/parsed_receipt.dart';
import 'receipt_query_engine.dart';
import 'spatial_line_reconstructor.dart';

/// Deterministic, 100% offline multi-locale (TR / EN) receipt text parser.
///
/// All regular expressions and keyword tables are compiled once as static
/// constants, and per-line ASCII folding is computed once per document for
/// sub-millisecond parsing latency.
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

  // Precompiled static regular expressions (zero per-parse recompilation).
  static final RegExp _numericDmyRegex = RegExp(
    r'(?<![0-9A-Za-z])([0-3OolI][0-9OolISsB])[\./\-]([0-3OolI][0-9OolISsB])[\./\-](2[0OolI][0-9OolISsB]{2}|[0-9OolISsB]{2})(?![0-9])',
  );
  static final RegExp _numericYmdRegex = RegExp(
    r'(?<![0-9])(2[0OolI][0-9OolISsB]{2})[\./\-]([0-1OolI][0-9OolISsB])[\./\-]([0-3OolI][0-9OolISsB])(?![0-9])',
  );
  static final RegExp _namedDayFirstRegex = RegExp(
    r'\b([0-3]?[0-9])\s+([a-zA-ZçğıöşüÇĞİÖŞÜ]{3,12})\.?\s+(20\d{2})\b',
  );
  static final RegExp _namedMonthFirstRegex = RegExp(
    r'\b([a-zA-Z]{3,12})\.?\s+([0-3]?[0-9]),?\s+(20\d{2})\b',
  );
  static final RegExp _amountRegex = RegExp(
    r'(?:[\$€£₺]\s*)?([0-9OolISsB]{1,3}(?:[\.,][0-9OolISsB]{3})*[\.,][0-9OolISsB]{2}|[0-9OolISsB]+[\.,][0-9OolISsB]{2})(?:\s*(?:TL|TRY|USD|EUR|GBP|₺|\$|€|£))?',
    caseSensitive: false,
  );
  static final RegExp _tryCurrencyRegex = RegExp(
    r'\b(TL|TRY)\b',
    caseSensitive: false,
  );
  static final RegExp _eurCurrencyRegex = RegExp(
    r'\bEUR\b',
    caseSensitive: false,
  );
  static final RegExp _gbpCurrencyRegex = RegExp(
    r'\bGBP\b',
    caseSensitive: false,
  );
  static final RegExp _usdCurrencyRegex = RegExp(
    r'\bUSD\b',
    caseSensitive: false,
  );
  static final RegExp _explicitMerchantRegex = RegExp(
    r'^(?:SATICI|MAGAZA|MAĞAZA|STORE|MERCHANT|VENDOR|FIRMA|FİRMA)\s*[:\-]\s*(.+)$',
    caseSensitive: false,
  );
  static final RegExp _telWordRegex = RegExp(r'\btel\b');
  static final RegExp _letterRegex = RegExp(r'[A-Za-zÇĞİÖŞÜçğıöşü]');
  static final RegExp _digitRegex = RegExp(r'\d');
  static final RegExp _merchantEdgeTrimRegex = RegExp(
    r'^[\*\-\=\s]+|[\*\-\=\s]+$',
  );
  static final RegExp _multiSpaceRegex = RegExp(r'\s{2,}');
  static final RegExp _warrantyBeforeRegex = RegExp(
    r'\b(\d{1,2})\s*(yil|yillik|year|years|yr|yrs|ay|aylik|month|months|mo)\b[^.\n]{0,24}\b(garanti[a-z]*|warranty)\b',
    caseSensitive: false,
  );
  static final RegExp _warrantyAfterRegex = RegExp(
    r'\b(garanti[a-z]*|warranty)\b[^0-9\n]{0,24}\b(\d{1,2})\s*(yil|yillik|year|years|yr|yrs|ay|aylik|month|months|mo)\b',
    caseSensitive: false,
  );
  static final RegExp _serialPatternRegex = RegExp(
    r'\b(?:SERI\s*NO|SERİ\s*NO|SERIAL\s*(?:NO|NUMBER|#)?|S\/N|IMEI|FATURA\s*NO|INVOICE\s*(?:NO|NUMBER|#)|BELGE\s*NO|FIS\s*NO|FİŞ\s*NO|ORDER\s*(?:NO|#)|SIPARIS\s*NO|SİPARİŞ\s*NO)\s*[:#\-]?\s*([A-Z0-9][A-Z0-9\-/]{3,24})\b',
    caseSensitive: false,
  );

  // Compile-time constant keyword tables.
  static const List<String> _datePositiveKeywords = [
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
  static const List<String> _dateNegativeKeywords = [
    'son kullanma',
    'vade',
    'expiry',
    'exp date',
    'garanti bitis',
    'valid until',
    'due date',
  ];
  static const List<String> _strongTotalKeywords = [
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
  static const List<String> _mediumTotalKeywords = [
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
  static const List<String> _amountNegativeKeywords = [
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
  static const List<String> _merchantExcludedTokens = [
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
  static const List<String> _companyBoostTokens = [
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

  /// Parses an [OcrDocument] into structured receipt fields with confidence
  /// scores and timing telemetry.
  static ParsedReceipt parse(OcrDocument document, {DateTime? referenceDate}) {
    final stopwatch = Stopwatch()..start();
    final refDate = referenceDate ?? DateTime.now();

    final lines = SpatialLineReconstructor.reconstructLines(document);
    final reconstructedText = lines.join('\n');
    final normLines = List<String>.generate(
      lines.length,
      (i) => _asciiLower(lines[i]),
      growable: false,
    );
    final docCurrency = _detectCurrency(reconstructedText);

    final storeName = _extractMerchant(lines, normLines);
    final purchaseDate = _extractDate(lines, normLines, docCurrency, refDate);
    final (amount, currency) = _extractAmountAndCurrency(
      lines,
      normLines,
      docCurrency,
    );
    final warrantyMonths = _extractWarrantyMonths(lines, normLines);
    final serialNumber = _extractSerialNumber(lines, normLines);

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
  /// (e.g., `O` -> `0`, `l`/`I` -> `1`, `S` -> `5`) in a single pass.
  static String normalizeNumericToken(String token) {
    final buffer = StringBuffer();
    for (var i = 0; i < token.length; i++) {
      final code = token.codeUnitAt(i);
      switch (code) {
        case 0x4F: // 'O'
        case 0x6F: // 'o'
          buffer.writeCharCode(0x30); // '0'
        case 0x6C: // 'l'
        case 0x49: // 'I'
        case 0x7C: // '|'
          buffer.writeCharCode(0x31); // '1'
        case 0x53: // 'S'
        case 0x73: // 's'
          buffer.writeCharCode(0x35); // '5'
        case 0x42: // 'B'
          buffer.writeCharCode(0x38); // '8'
        default:
          buffer.writeCharCode(code);
      }
    }
    return buffer.toString();
  }

  static String _asciiLower(String input) =>
      ReceiptQueryEngine.normalizeSearchText(input);

  // ---------------------------------------------------------------------------
  // 1. Date Extraction
  // ---------------------------------------------------------------------------

  static ExtractedField<DateTime>? _extractDate(
    List<String> lines,
    List<String> normLines,
    String? docCurrency,
    DateTime referenceDate,
  ) {
    final maxAllowedDate = DateTime(
      referenceDate.year,
      referenceDate.month,
      referenceDate.day + 2,
    );

    ExtractedField<DateTime>? best;
    var bestScore = -1.0;

    void consider(
      DateTime? dt,
      int lineIndex,
      String line,
      String norm,
      double bonus,
    ) {
      if (dt == null) return;
      if (dt.year < 2005 || dt.isAfter(maxAllowedDate)) return;

      var score = 0.62 + bonus;
      if (_datePositiveKeywords.any(norm.contains)) score += 0.28;
      if (_dateNegativeKeywords.any(norm.contains)) score -= 0.40;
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
      final norm = normLines[i];

      for (final match in _numericYmdRegex.allMatches(line)) {
        final y = int.tryParse(normalizeNumericToken(match.group(1)!));
        final m = int.tryParse(normalizeNumericToken(match.group(2)!));
        final d = int.tryParse(normalizeNumericToken(match.group(3)!));
        consider(_safeDate(y, m, d), i, line, norm, 0.04);
      }

      for (final match in _numericDmyRegex.allMatches(line)) {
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
          final isSlash = match.group(0)!.contains('/');
          final looksUs = isSlash && docCurrency == 'USD';
          parsed = looksUs
              ? _safeDate(year, rawA, rawB)
              : _safeDate(year, rawB, rawA);
        }
        consider(parsed, i, line, norm, 0.0);
      }

      for (final match in _namedDayFirstRegex.allMatches(line)) {
        final d = int.tryParse(match.group(1)!);
        final month = _monthLookup[_asciiLower(match.group(2)!)];
        final y = int.tryParse(match.group(3)!);
        consider(_safeDate(y, month, d), i, line, norm, 0.06);
      }

      for (final match in _namedMonthFirstRegex.allMatches(line)) {
        final month = _monthLookup[_asciiLower(match.group(1)!)];
        final d = int.tryParse(match.group(2)!);
        final y = int.tryParse(match.group(3)!);
        consider(_safeDate(y, month, d), i, line, norm, 0.06);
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
  _extractAmountAndCurrency(
    List<String> lines,
    List<String> normLines,
    String? inferredDocumentCurrency,
  ) {
    _AmountCandidate? best;

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final norm = normLines[i];
      final prevNorm = i > 0 ? normLines[i - 1] : '';

      final hasStrong = _strongTotalKeywords.any(norm.contains);
      final hasMedium = !hasStrong && _mediumTotalKeywords.any(norm.contains);
      final prevHasStrong =
          !hasStrong &&
          !hasMedium &&
          _strongTotalKeywords.any(prevNorm.contains) &&
          !_amountRegex.hasMatch(lines[i - 1]);
      final prevHasMedium =
          !hasStrong &&
          !hasMedium &&
          !prevHasStrong &&
          _mediumTotalKeywords.any(prevNorm.contains) &&
          !_amountRegex.hasMatch(lines[i - 1]);

      final hasNegative = _amountNegativeKeywords.any(norm.contains);
      final lineCurrency = _detectCurrency(line);

      for (final match in _amountRegex.allMatches(line)) {
        final rawNum = match.group(1)!;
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

    if (lastComma > lastDot) {
      final normalized = cleaned.replaceAll('.', '').replaceAll(',', '.');
      return double.tryParse(normalized);
    } else {
      final normalized = cleaned.replaceAll(',', '');
      return double.tryParse(normalized);
    }
  }

  static String? _detectCurrency(String text) {
    if (text.contains('₺') || _tryCurrencyRegex.hasMatch(text)) {
      return 'TRY';
    }
    if (text.contains('€') || _eurCurrencyRegex.hasMatch(text)) {
      return 'EUR';
    }
    if (text.contains('£') || _gbpCurrencyRegex.hasMatch(text)) {
      return 'GBP';
    }
    if (text.contains(r'$') || _usdCurrencyRegex.hasMatch(text)) {
      return 'USD';
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // 3. Merchant / Store Extraction
  // ---------------------------------------------------------------------------

  static ExtractedField<String>? _extractMerchant(
    List<String> lines,
    List<String> normLines,
  ) {
    if (lines.isEmpty) return null;

    final labelLimit = math.min(lines.length, 10);
    for (var i = 0; i < labelLimit; i++) {
      final match = _explicitMerchantRegex.firstMatch(lines[i]);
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

    ExtractedField<String>? best;
    var bestScore = -1.0;

    final scanLimit = math.min(lines.length, 8);
    for (var i = 0; i < scanLimit; i++) {
      final rawLine = lines[i].trim();
      final norm = normLines[i];

      if (rawLine.length < 2 || rawLine.length > 65) continue;
      if (_merchantExcludedTokens.any(norm.contains)) continue;
      if (_telWordRegex.hasMatch(norm)) continue;

      final letterCount = _letterRegex.allMatches(rawLine).length;
      final digitCount = _digitRegex.allMatches(rawLine).length;
      if (letterCount < 2 || digitCount > letterCount) continue;

      var score = 0.78 - (i * 0.08);
      if (_companyBoostTokens.any(norm.contains)) score += 0.14;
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
        .replaceAll(_merchantEdgeTrimRegex, '')
        .replaceAll(_multiSpaceRegex, ' ')
        .trim();
  }

  // ---------------------------------------------------------------------------
  // 4. Warranty Period Extraction
  // ---------------------------------------------------------------------------

  static ExtractedField<int>? _extractWarrantyMonths(
    List<String> lines,
    List<String> normLines,
  ) {
    for (var i = 0; i < lines.length; i++) {
      final norm = normLines[i];
      if (!norm.contains('garanti') && !norm.contains('warranty')) continue;

      final matchBefore = _warrantyBeforeRegex.firstMatch(norm);
      if (matchBefore != null) {
        final count = int.tryParse(matchBefore.group(1)!);
        final unit = matchBefore.group(2)!;
        final months = _toWarrantyMonths(count, unit);
        if (months != null) {
          return ExtractedField<int>(
            value: months,
            confidence: 0.92,
            sourceLine: lines[i],
          );
        }
      }

      final matchAfter = _warrantyAfterRegex.firstMatch(norm);
      if (matchAfter != null) {
        final count = int.tryParse(matchAfter.group(2)!);
        final unit = matchAfter.group(3)!;
        final months = _toWarrantyMonths(count, unit);
        if (months != null) {
          return ExtractedField<int>(
            value: months,
            confidence: 0.90,
            sourceLine: lines[i],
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

  static ExtractedField<String>? _extractSerialNumber(
    List<String> lines,
    List<String> normLines,
  ) {
    ExtractedField<String>? best;
    var bestPriority = -1;

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final match = _serialPatternRegex.firstMatch(line);
      if (match == null) continue;
      final token = match.group(1)!.trim();
      if (!_digitRegex.hasMatch(token)) continue;

      final norm = normLines[i];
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

import 'text_normalizer.dart';

class ParsedQrisReceipt {
  final int amount;
  final String merchant;
  final String? sourceApp;
  final bool isIncome;
  final String rawText;

  const ParsedQrisReceipt({
    required this.amount,
    required this.merchant,
    this.sourceApp,
    required this.isIncome,
    required this.rawText,
  });

  /// Display note shown in SakuChat card & Dashboard (e.g. "Kopi Kenangan (BCA)").
  String get displayNote {
    final cleanMerchant = merchant.trim();
    if (cleanMerchant.isNotEmpty && sourceApp != null) {
      return '$cleanMerchant ($sourceApp)';
    }
    if (cleanMerchant.isNotEmpty) return cleanMerchant;
    if (sourceApp != null) return 'Pembayaran $sourceApp';
    return 'Pembayaran QRIS';
  }

  /// Normalized phrase fed into user_dictionary & TfidfClassifier.
  String get normalizedForNlp {
    final norm = TextNormalizer.normalizeForNlp(merchant);
    if (norm.isNotEmpty) return norm;
    return TextNormalizer.normalizePhrase(displayNote);
  }
}

class QrisReceiptParser {
  static final RegExp _currencyPattern = RegExp(
    r'(?:rp\.?|idr)\s*[-+]?\s*(\d{1,3}(?:[.,]\d{3})+(?:[.,]\d{1,2})?|\d+(?:[.,]\d{1,2})?)',
    caseSensitive: false,
  );

  static final RegExp _groupedBarePattern = RegExp(
    r'(?:^|[^\d])(\d{1,3}(?:[.,]\d{3})+)(?:[.,]\d{2})?(?:$|[^\d])',
  );

  static final RegExp _strongTotalLabel = RegExp(
    r'\b(?:total\s+bayar|total\s+pembayaran|total\s+transaksi|total\s+tagihan|total\s+debit|grand\s+total|total)\b',
    caseSensitive: false,
  );

  static final RegExp _secondaryAmountLabel = RegExp(
    r'\b(?:nominal\s+transaksi|nominal|jumlah\s+bayar|jumlah\s+transfer|jumlah|amount|dibayar)\b',
    caseSensitive: false,
  );

  static final RegExp _ignoredAmountLine = RegExp(
    r'\b(?:biaya\s+admin|biaya\s+layanan|admin|fee|saldo|sisa\s+saldo|cashback|poin|point|coins|koin|diskon|potongan|voucher|limit)\b',
    caseSensitive: false,
  );

  static final RegExp _merchantLabel = RegExp(
    r'^\s*(?:nama\s+merchant|merchant\s+name|merchant|nama\s+penerima|penerima|dibayar\s+ke|bayar\s+ke|tujuan\s+transaksi|tujuan|kepada|kirim\s+ke|ke)\s*[:\-]?\s*(.*)$',
    caseSensitive: false,
  );

  static final RegExp _incomePattern = RegExp(
    r'\b(?:uang\s+masuk|transfer\s+masuk|dana\s+masuk|terima\s+uang|diterima\s+dari|berhasil\s+diterima)\b',
    caseSensitive: false,
  );

  static final RegExp _boilerplateLine = RegExp(
    r'^(?:pembayaran\s+berhasil|transaksi\s+berhasil|transfer\s+berhasil|berhasil|sukses|success|status|rincian\s+transaksi|detail\s+transaksi|detail\s+pembayaran|bukti\s+transaksi|bukti\s+pembayaran|struk|qris|pembayaran\s+qris|qr\s+bayar|bayar\s+qris|metode\s+pembayaran|sumber\s+dana|sumber\s+rekening|rekening\s+sumber|tanggal|waktu|no\.?\s*ref|nomor\s+referensi|id\s+transaksi|rrn|acquirer|issuer|nmid|pan|mpan|cpan|terminal|lokasi|kota|catatan|bagikan|selesai|unduh|download|lihat\s+detail|total.*|nominal.*|biaya.*|jumlah.*)$',
    caseSensitive: false,
  );

  static const List<(String, String)> _sourceDetectors = [
    ('mybca', 'BCA'),
    ('m-bca', 'BCA'),
    ('bca mobile', 'BCA'),
    ('bank central asia', 'BCA'),
    (' bca', 'BCA'),
    ('bca ', 'BCA'),
    ('livin', 'Mandiri'),
    ('bank mandiri', 'Mandiri'),
    ('mandiri', 'Mandiri'),
    ('brimo', 'BRI'),
    ('bank bri', 'BRI'),
    ('wondr', 'BNI'),
    ('bank bni', 'BNI'),
    ('gopay', 'GoPay'),
    ('gojek', 'GoPay'),
    ('shopeepay', 'ShopeePay'),
    ('spay', 'ShopeePay'),
    ('seabank', 'SeaBank'),
    ('bank jago', 'Jago'),
    ('jago', 'Jago'),
    ('ovo', 'OVO'),
    ('dana', 'DANA'),
    ('bsi mobile', 'BSI'),
    ('byond', 'BSI'),
    ('qris', 'QRIS'),
  ];

  /// Attempts to parse an Indonesian QRIS / bank / e-wallet receipt from OCR or shared text.
  /// Returns null if no reliable payment amount can be found.
  static ParsedQrisReceipt? parse(String rawText) {
    final lines = rawText
        .split(RegExp(r'[\r\n]+'))
        .map((l) => l.replaceAll(RegExp(r'\s+'), ' ').trim())
        .where((l) => l.isNotEmpty)
        .toList();

    if (lines.isEmpty) return null;

    final amount = _extractTotalAmount(lines);
    if (amount == null || amount <= 0) return null;

    final fullLower = ' ${lines.join(' ').toLowerCase()} ';
    final sourceApp = _detectSourceApp(fullLower);
    final isIncome = _incomePattern.hasMatch(fullLower);
    final merchant = _extractMerchant(lines, sourceApp);

    return ParsedQrisReceipt(
      amount: amount,
      merchant: merchant,
      sourceApp: sourceApp,
      isIncome: isIncome,
      rawText: rawText.trim(),
    );
  }

  static String? _detectSourceApp(String paddedLower) {
    for (final (keyword, label) in _sourceDetectors) {
      if (paddedLower.contains(keyword)) {
        return label;
      }
    }
    return null;
  }

  static int? _extractTotalAmount(List<String> lines) {
    // Priority 1: Explicit Total label on same line or next line
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (_ignoredAmountLine.hasMatch(line)) continue;
      if (_strongTotalLabel.hasMatch(line)) {
        final sameLine = _extractCurrencyFromLine(line, allowBareGrouped: true);
        if (sameLine != null && sameLine > 0) return sameLine;
        if (i + 1 < lines.length && !_ignoredAmountLine.hasMatch(lines[i + 1])) {
          final nextLine =
              _extractCurrencyFromLine(lines[i + 1], allowBareGrouped: true);
          if (nextLine != null && nextLine > 0) return nextLine;
        }
      }
    }

    // Priority 2: Secondary amount label (Nominal / Jumlah / Amount)
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (_ignoredAmountLine.hasMatch(line)) continue;
      if (_secondaryAmountLabel.hasMatch(line)) {
        final sameLine = _extractCurrencyFromLine(line, allowBareGrouped: true);
        if (sameLine != null && sameLine > 0) return sameLine;
        if (i + 1 < lines.length && !_ignoredAmountLine.hasMatch(lines[i + 1])) {
          final nextLine =
              _extractCurrencyFromLine(lines[i + 1], allowBareGrouped: true);
          if (nextLine != null && nextLine > 0) return nextLine;
        }
      }
    }

    // Priority 3: Largest explicit Rp/IDR amount on non-ignored lines
    int? best;
    for (final line in lines) {
      if (_ignoredAmountLine.hasMatch(line)) continue;
      final val = _extractCurrencyFromLine(line, allowBareGrouped: false);
      if (val != null && val > 0 && (best == null || val > best)) {
        best = val;
      }
    }
    return best;
  }

  static int? _extractCurrencyFromLine(
    String line, {
    required bool allowBareGrouped,
  }) {
    final m = _currencyPattern.firstMatch(line);
    if (m != null) {
      return _parseNumberString(m.group(1)!);
    }
    if (allowBareGrouped) {
      final g = _groupedBarePattern.firstMatch(line);
      if (g != null) {
        return _parseNumberString(g.group(1)!);
      }
    }
    return null;
  }

  static int? _parseNumberString(String raw) {
    var s = raw.trim();
    // Strip trailing decimal cents (,00 or .00) when followed by 2 digits at end
    if (RegExp(r'[.,]\d{2}$').hasMatch(s) && s.length > 3) {
      final sepPos = s.length - 3;
      final prefix = s.substring(0, sepPos);
      // Only treat as decimal cents if prefix has a different separator or >= 1 digit
      if (prefix.contains('.') || prefix.contains(',') || prefix.length >= 3) {
        final sep = s[sepPos];
        // e.g. "25.000,00" (sep=',') or "25,000.00" (sep='.') or "15000.00"
        final hasSameSepInPrefix = prefix.contains(sep);
        if (!hasSameSepInPrefix) {
          s = prefix;
        }
      }
    }
    final digits = s.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty || digits.length > 12) return null;
    final val = int.tryParse(digits);
    return (val != null && val >= 100) ? val : null;
  }

  static String _extractMerchant(List<String> lines, String? sourceApp) {
    // Priority 1: Explicit merchant/recipient label
    for (var i = 0; i < lines.length; i++) {
      final m = _merchantLabel.firstMatch(lines[i]);
      if (m != null) {
        final sameLineVal = _cleanMerchantName(m.group(1) ?? '');
        if (_isValidMerchantCandidate(sameLineVal, sourceApp)) {
          return _toReadableCase(sameLineVal);
        }
        if (i + 1 < lines.length) {
          final nextVal = _cleanMerchantName(lines[i + 1]);
          if (_isValidMerchantCandidate(nextVal, sourceApp)) {
            return _toReadableCase(nextVal);
          }
        }
      }
    }

    // Priority 2: First plausible clean merchant line in top half of receipt
    final scanLimit = (lines.length * 0.7).ceil().clamp(1, lines.length);
    for (var i = 0; i < scanLimit; i++) {
      final cleaned = _cleanMerchantName(lines[i]);
      if (_isValidMerchantCandidate(cleaned, sourceApp)) {
        return _toReadableCase(cleaned);
      }
    }

    return '';
  }

  static String _cleanMerchantName(String raw) {
    var s = raw.trim();
    // Remove leading/trailing punctuation and QRIS ID suffixes
    s = s.replaceAll(RegExp(r'\bID\d{6,}\b', caseSensitive: false), '');
    s = s.replaceAll(RegExp(r'^[:\-\s•·]+|[:\-\s•·]+$'), '');
    s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
    return s;
  }

  static bool _isValidMerchantCandidate(String candidate, String? sourceApp) {
    if (candidate.length < 3 || candidate.length > 48) return false;
    // Must contain at least 2 letters
    if (RegExp(r'[a-zA-Z]').allMatches(candidate).length < 2) return false;
    // Reject currency / date / pure-code lines
    if (_currencyPattern.hasMatch(candidate)) return false;
    if (RegExp(r'\b\d{1,2}[:/.-]\d{1,2}[:/.-]\d{2,4}\b').hasMatch(candidate)) {
      return false;
    }
    if (RegExp(r'\b\d{1,2}\s+(?:jan|feb|mar|apr|mei|jun|jul|agu|agt|sep|okt|nov|des)\w*\s+\d{2,4}\b', caseSensitive: false).hasMatch(candidate)) {
      return false;
    }
    if (RegExp(r'\b\d{2}:\d{2}\b').hasMatch(candidate)) return false;
    if (_boilerplateLine.hasMatch(candidate)) return false;
    if (_ignoredAmountLine.hasMatch(candidate)) return false;
    // Reject if it's ONLY the bank/app name itself (e.g. "BCA Mobile", "GoPay")
    final lower = candidate.toLowerCase();
    if (sourceApp != null &&
        (lower == sourceApp.toLowerCase() ||
            lower == 'bca mobile' ||
            lower == 'livin by mandiri' ||
            lower == "livin' by mandiri" ||
            lower == 'mybca' ||
            lower == 'brimo')) {
      return false;
    }
    return true;
  }

  static String _toReadableCase(String input) {
    // Convert ALL CAPS merchant names (e.g. "KOPI KENANGAN") to clean Title Case
    final isMostlyUpper = input == input.toUpperCase();
    if (!isMostlyUpper) return input;

    const keepUpper = {'QRIS', 'BCA', 'BRI', 'BNI', 'BSI', 'OVO', 'ATM', 'ID', 'GI', 'KFC', 'MCD', 'XXI', 'CGV'};
    return input.split(' ').map((word) {
      if (word.isEmpty) return word;
      if (keepUpper.contains(word.toUpperCase())) return word.toUpperCase();
      return word[0].toUpperCase() + word.substring(1).toLowerCase();
    }).join(' ');
  }
}

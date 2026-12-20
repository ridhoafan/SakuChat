class AmountParseResult {
  final int amount;
  final String matchedToken;
  final String textWithoutAmount;

  const AmountParseResult({
    required this.amount,
    required this.matchedToken,
    required this.textWithoutAmount,
  });
}

class AmountParser {
  // Priority 0a: Combined thousand + hundred (e.g. "25 ribu 500", "15rb 500")
  static final RegExp _combinedRibuPattern = RegExp(
    r'\b(\d+)\s*(?:rb|ribu|k)\s+(\d{3})\b',
    caseSensitive: false,
  );

  // Priority 0b: Word-based Indonesian amounts (longest phrases first)
  static final List<(RegExp, int Function(RegExpMatch))> _wordPatterns = [
    (
      RegExp(
        r'\b(\d+|satu|dua|tiga|empat|lima|enam|tujuh|delapan|sembilan)\s+setengah\s+juta\b',
        caseSensitive: false,
      ),
      (m) => (_parseSmallWordOrDigit(m.group(1)!) * 1000000 + 500000),
    ),
    (RegExp(r'\bsetengah\s+juta\b', caseSensitive: false), (_) => 500000),
    (RegExp(r'\bseperempat\s+juta\b', caseSensitive: false), (_) => 250000),
    (RegExp(r'\bsejuta\b', caseSensitive: false), (_) => 1000000),
    (RegExp(r'\blima\s+ratus\s+ribu\b', caseSensitive: false), (_) => 500000),
    (RegExp(r'\btiga\s+ratus\s+ribu\b', caseSensitive: false), (_) => 300000),
    (RegExp(r'\bdua\s+ratus\s+ribu\b', caseSensitive: false), (_) => 200000),
    (RegExp(r'\bseratus\s+ribu\b', caseSensitive: false), (_) => 100000),
    (RegExp(r'\blima\s+puluh\s+ribu\b', caseSensitive: false), (_) => 50000),
    (RegExp(r'\bdua\s+puluh\s+ribu\b', caseSensitive: false), (_) => 20000),
    (RegExp(r'\bsepuluh\s+ribu\b', caseSensitive: false), (_) => 10000),
    (RegExp(r'\bseribu\b', caseSensitive: false), (_) => 1000),
  ];

  // Priority 1: Explicit multiplier suffix (rb, ribu, k, jt, juta)
  static final RegExp _suffixedPattern = RegExp(
    r'(?:^|(?<=[\s(\-+:]))(?:rp\.?\s*)?(\d+(?:[.,]\d+)?)\s*(rb|ribu|k|jt|juta)\b',
    caseSensitive: false,
  );

  // Priority 2: Explicit Rp prefix with integer / thousands-grouped number
  static final RegExp _rpPrefixedPattern = RegExp(
    r'\brp\.?\s*(\d{1,3}(?:[.,]\d{3})+(?:[.,]\d{1,2})?|\d+)\b',
    caseSensitive: false,
  );

  // Priority 3: Thousands-formatted bare number (e.g. 15.000, 1.250.000)
  static final RegExp _thousandsGroupedPattern = RegExp(
    r'\b(\d{1,3}(?:\.\d{3})+)(?:,\d{1,2})?\b',
  );

  // Priority 4: Indonesian colloquial money slang
  static const Map<String, int> _slangAmounts = {
    'goceng': 5000,
    'ceban': 10000,
    'noban': 20000,
    'goban': 50000,
    'gocap': 50000,
    'cepek': 100000,
  };
  static final RegExp _slangPattern = RegExp(
    r'\b(goceng|ceban|noban|goban|gocap|cepek)\b',
    caseSensitive: false,
  );

  // Priority 5: Plain integer >= 100
  static final RegExp _plainNumberPattern = RegExp(r'\b(\d{3,})\b');

  static int _parseSmallWordOrDigit(String raw) {
    final lower = raw.toLowerCase();
    const map = {
      'satu': 1,
      'dua': 2,
      'tiga': 3,
      'empat': 4,
      'lima': 5,
      'enam': 6,
      'tujuh': 7,
      'delapan': 8,
      'sembilan': 9,
    };
    return map[lower] ?? (int.tryParse(lower) ?? 0);
  }

  static AmountParseResult? parse(String input) {
    final text = input.trim();
    if (text.isEmpty) return null;

    // 0a. Combined thousand + remainder (e.g. "25 ribu 500")
    final combinedMatch = _combinedRibuPattern.allMatches(text).toList();
    if (combinedMatch.isNotEmpty) {
      final match = combinedMatch.last;
      final thousands = int.tryParse(match.group(1)!) ?? 0;
      final rem = int.tryParse(match.group(2)!) ?? 0;
      final amount = thousands * 1000 + rem;
      if (amount > 0) {
        return _buildResult(text, match, amount);
      }
    }

    // 0b. Word-based Indonesian nominal phrases
    for (final (pattern, compute) in _wordPatterns) {
      final match = pattern.firstMatch(text);
      if (match != null) {
        final amount = compute(match);
        if (amount > 0) {
          return _buildResult(text, match, amount);
        }
      }
    }

    // 1. Suffixed multiplier
    final suffixedMatches = _suffixedPattern.allMatches(text).toList();
    if (suffixedMatches.isNotEmpty) {
      final match = suffixedMatches.last;
      final numStr = match.group(1)!.replaceAll(',', '.');
      final unit = match.group(2)!.toLowerCase();
      final value = double.tryParse(numStr);
      if (value != null && value > 0) {
        final multiplier = (unit == 'jt' || unit == 'juta') ? 1000000 : 1000;
        final amount = (value * multiplier).round();
        if (amount > 0) {
          return _buildResult(text, match, amount);
        }
      }
    }

    // 2. Rp-prefixed number
    final rpMatches = _rpPrefixedPattern.allMatches(text).toList();
    if (rpMatches.isNotEmpty) {
      final match = rpMatches.last;
      final amount = _parseGroupedInt(match.group(1)!);
      if (amount != null && amount > 0) {
        return _buildResult(text, match, amount);
      }
    }

    // 3. Thousands-grouped number (e.g. 25.000)
    final groupedMatches = _thousandsGroupedPattern.allMatches(text).toList();
    if (groupedMatches.isNotEmpty) {
      final match = groupedMatches.last;
      final digitsOnly = match.group(1)!.replaceAll('.', '');
      final amount = int.tryParse(digitsOnly);
      if (amount != null && amount > 0) {
        return _buildResult(text, match, amount);
      }
    }

    // 4. Colloquial slang
    final slangMatches = _slangPattern.allMatches(text).toList();
    if (slangMatches.isNotEmpty) {
      final match = slangMatches.last;
      final key = match.group(1)!.toLowerCase();
      final amount = _slangAmounts[key];
      if (amount != null && amount > 0) {
        return _buildResult(text, match, amount);
      }
    }

    // 5. Plain integer >= 100
    final plainMatches = _plainNumberPattern.allMatches(text).toList();
    if (plainMatches.isNotEmpty) {
      final match = plainMatches.last;
      final amount = int.tryParse(match.group(1)!);
      if (amount != null && amount >= 100) {
        return _buildResult(text, match, amount);
      }
    }

    return null;
  }

  static int? _parseGroupedInt(String raw) {
    var s = raw.trim();
    if (RegExp(r'[.,]\d{2}$').hasMatch(s) && s.length > 3) {
      final sepIdx = s.length - 3;
      final prefix = s.substring(0, sepIdx);
      if (prefix.contains('.') || prefix.contains(',')) {
        s = prefix;
      }
    }
    final digitsOnly = s.replaceAll(RegExp(r'[.,]'), '');
    return int.tryParse(digitsOnly);
  }

  static AmountParseResult _buildResult(
    String fullText,
    RegExpMatch match,
    int amount,
  ) {
    final before = fullText.substring(0, match.start);
    final after = fullText.substring(match.end);
    final remaining = '$before $after'.replaceAll(RegExp(r'\s+'), ' ').trim();
    return AmountParseResult(
      amount: amount,
      matchedToken: fullText.substring(match.start, match.end).trim(),
      textWithoutAmount: remaining,
    );
  }
}

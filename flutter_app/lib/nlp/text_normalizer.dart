class TextNormalizer {
  static final RegExp _amountPattern = RegExp(
    r'\b(?:rp\.?\s*)?\d+(?:[.,]\d+)*\s*(?:rb|ribu|k|jt|juta)?\b',
    caseSensitive: false,
  );
  static final RegExp _slangAmountPattern = RegExp(
    r'\b(?:goceng|ceban|noban|goban|gocap|cepek)\b',
    caseSensitive: false,
  );
  static final RegExp _datePattern = RegExp(
    r'\b(?:kemarin\s+lusa|hari\s+ini|\d+\s+hari\s+lalu|kemarin|tadi|barusan|lusa|besok)\b',
    caseSensitive: false,
  );
  static final RegExp _nonWordPattern = RegExp(r'[^\w\s]', unicode: true);
  static final RegExp _whitespacePattern = RegExp(r'\s+');

  /// Exact mirror of ml/generate_dataset.py::normalize_for_nlp
  static String normalizeForNlp(String text) {
    var s = text.toLowerCase().trim();
    s = s.replaceAll(_datePattern, ' ');
    s = s.replaceAll(_slangAmountPattern, ' ');
    s = s.replaceAll(_amountPattern, ' ');
    s = s.replaceAll(_nonWordPattern, ' ');
    s = s.replaceAll(_whitespacePattern, ' ').trim();
    return s;
  }

  /// Normalizes a goal name or dictionary phrase (keeps letters/numbers/spaces).
  static String normalizePhrase(String text) {
    var s = text.toLowerCase().trim();
    s = s.replaceAll(_nonWordPattern, ' ');
    s = s.replaceAll(_whitespacePattern, ' ').trim();
    return s;
  }

  /// Creates a clean, human-readable note for display in cards & history.
  static String formatDisplayNote(String cleanedText, String fallbackRaw) {
    final trimmed = cleanedText
        .replaceAll(RegExp(r'^[,;:\-\s]+|[,;:\-\s]+$'), '')
        .replaceAll(_whitespacePattern, ' ')
        .trim();
    final source = trimmed.isNotEmpty ? trimmed : fallbackRaw.trim();
    if (source.isEmpty) return 'Transaksi';
    return source[0].toUpperCase() + source.substring(1);
  }
}

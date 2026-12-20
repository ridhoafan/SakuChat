import 'amount_parser.dart';
import 'date_parser.dart';
import 'text_normalizer.dart';

class ParsedTransactionSegment {
  final String rawSegment;
  final int amount;
  final DateTime transactionDate;
  final String note;
  final String normalizedText;

  const ParsedTransactionSegment({
    required this.rawSegment,
    required this.amount,
    required this.transactionDate,
    required this.note,
    required this.normalizedText,
  });
}

class TransactionSegmenter {
  static final RegExp _lineBreakOrSemi = RegExp(r'[\r\n;]+');
  static final RegExp _commaSpace = RegExp(r',\s+');
  static final RegExp _conjunction = RegExp(
    r'\s+(?:dan|sama|\+)\s+',
    caseSensitive: false,
  );

  /// Splits a user message into one or more parsed transaction segments.
  /// Only splits on commas/conjunctions if EVERY resulting chunk contains a valid amount.
  static List<ParsedTransactionSegment> extractSegments(
    String input, {
    DateTime? referenceDate,
  }) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return const [];

    final now = referenceDate ?? DateTime.now();
    // Message-level default date (e.g., "kemarin kopi 15rb, parkir 2rb")
    final messageDateParse = DateParser.parse(trimmed, referenceDate: now);

    final rawChunks = _splitRecursively(trimmed, now);
    final results = <ParsedTransactionSegment>[];

    for (final chunk in rawChunks) {
      final dateRes = DateParser.parse(chunk, referenceDate: now);
      final effectiveDate =
          dateRes.wasExplicit ? dateRes.date : messageDateParse.date;
      final amountRes = AmountParser.parse(dateRes.textWithoutDate);
      if (amountRes == null) continue;

      final note = TextNormalizer.formatDisplayNote(
        amountRes.textWithoutAmount,
        chunk,
      );
      final normalized = TextNormalizer.normalizeForNlp(chunk);

      results.add(
        ParsedTransactionSegment(
          rawSegment: chunk.trim(),
          amount: amountRes.amount,
          transactionDate: effectiveDate,
          note: note,
          normalizedText: normalized.isNotEmpty
              ? normalized
              : TextNormalizer.normalizePhrase(note),
        ),
      );
    }

    return results;
  }

  static List<String> _splitRecursively(String text, DateTime now) {
    final lines = text
        .split(_lineBreakOrSemi)
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    final output = <String>[];
    for (final line in lines) {
      final byComma = _trySafeSplit(line, _commaSpace, now);
      for (final part in byComma) {
        output.addAll(_trySafeSplit(part, _conjunction, now));
      }
    }
    return output;
  }

  static List<String> _trySafeSplit(
    String text,
    RegExp delimiter,
    DateTime now,
  ) {
    final parts = text
        .split(delimiter)
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (parts.length <= 1) return [text];

    final allHaveAmounts = parts.every((p) {
      final dateStripped = DateParser.parse(p, referenceDate: now).textWithoutDate;
      return AmountParser.parse(dateStripped) != null;
    });

    return allHaveAmounts ? parts : [text];
  }
}

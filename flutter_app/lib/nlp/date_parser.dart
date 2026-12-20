class DateParseResult {
  final DateTime date;
  final String textWithoutDate;
  final bool wasExplicit;

  const DateParseResult({
    required this.date,
    required this.textWithoutDate,
    required this.wasExplicit,
  });
}

class DateParser {
  static final RegExp _kemarinLusa = RegExp(
    r'\bkemarin\s+lusa\b',
    caseSensitive: false,
  );
  static final RegExp _nHariLalu = RegExp(
    r'\b(\d+)\s+hari\s+lalu\b',
    caseSensitive: false,
  );
  static final RegExp _mingguLalu = RegExp(
    r'\b(?:minggu|pekan)\s+lalu\b',
    caseSensitive: false,
  );
  static final RegExp _kemarin = RegExp(r'\bkemarin\b', caseSensitive: false);
  static final RegExp _hariIni = RegExp(
    r'\b(?:hari\s+ini|tadi|barusan)\b',
    caseSensitive: false,
  );
  static final RegExp _besok = RegExp(r'\bbesok\b', caseSensitive: false);
  static final RegExp _lusa = RegExp(r'\blusa\b', caseSensitive: false);

  static const Map<String, int> _monthMap = {
    'jan': 1,
    'januari': 1,
    'feb': 2,
    'februari': 2,
    'mar': 3,
    'maret': 3,
    'apr': 4,
    'april': 4,
    'mei': 5,
    'jun': 6,
    'juni': 6,
    'jul': 7,
    'juli': 7,
    'agu': 8,
    'agt': 8,
    'agustus': 8,
    'sep': 9,
    'sept': 9,
    'september': 9,
    'okt': 10,
    'oktober': 10,
    'nov': 11,
    'november': 11,
    'des': 12,
    'desember': 12,
  };

  static final RegExp _dayMonthPattern = RegExp(
    r'\b(?:tgl\.?\s*|tanggal\s+)?(\d{1,2})\s+(januari|februari|maret|april|mei|juni|juli|agustus|september|oktober|november|desember|jan|feb|mar|apr|jun|jul|agu|agt|sept|sep|okt|nov|des)\b',
    caseSensitive: false,
  );

  static final RegExp _tglOnlyPattern = RegExp(
    r'\b(?:tgl\.?\s*|tanggal\s+)(\d{1,2})\b',
    caseSensitive: false,
  );

  static DateParseResult parse(String input, {DateTime? referenceDate}) {
    final now = referenceDate ?? DateTime.now();

    if (_kemarinLusa.hasMatch(input)) {
      return DateParseResult(
        date: now.subtract(const Duration(days: 2)),
        textWithoutDate: _clean(input.replaceAll(_kemarinLusa, ' ')),
        wasExplicit: true,
      );
    }

    final nMatch = _nHariLalu.firstMatch(input);
    if (nMatch != null) {
      final days = int.tryParse(nMatch.group(1) ?? '') ?? 0;
      return DateParseResult(
        date: now.subtract(Duration(days: days)),
        textWithoutDate: _clean(input.replaceAll(_nHariLalu, ' ')),
        wasExplicit: true,
      );
    }

    if (_mingguLalu.hasMatch(input)) {
      return DateParseResult(
        date: now.subtract(const Duration(days: 7)),
        textWithoutDate: _clean(input.replaceAll(_mingguLalu, ' ')),
        wasExplicit: true,
      );
    }

    // Specific day + month (e.g. "12 des", "tgl 5 november")
    final dmMatch = _dayMonthPattern.firstMatch(input);
    if (dmMatch != null) {
      final day = int.tryParse(dmMatch.group(1) ?? '') ?? 0;
      final monthKey = (dmMatch.group(2) ?? '').toLowerCase();
      final month = _monthMap[monthKey];
      if (month != null && day >= 1 && day <= 31) {
        var year = now.year;
        final maxDay = DateTime(year, month + 1, 0).day;
        final safeDay = day.clamp(1, maxDay);
        var candidate = DateTime(year, month, safeDay, now.hour, now.minute);
        if (candidate.difference(now).inDays > 7) {
          year -= 1;
          final prevMax = DateTime(year, month + 1, 0).day;
          candidate =
              DateTime(year, month, day.clamp(1, prevMax), now.hour, now.minute);
        }
        return DateParseResult(
          date: candidate,
          textWithoutDate: _clean(
            input.replaceRange(dmMatch.start, dmMatch.end, ' '),
          ),
          wasExplicit: true,
        );
      }
    }

    // Specific "tgl D" / "tanggal D"
    final tglMatch = _tglOnlyPattern.firstMatch(input);
    if (tglMatch != null) {
      final day = int.tryParse(tglMatch.group(1) ?? '') ?? 0;
      if (day >= 1 && day <= 31) {
        var year = now.year;
        var month = now.month;
        if (day > now.day) {
          month -= 1;
          if (month < 1) {
            month = 12;
            year -= 1;
          }
        }
        final maxDay = DateTime(year, month + 1, 0).day;
        final candidate =
            DateTime(year, month, day.clamp(1, maxDay), now.hour, now.minute);
        return DateParseResult(
          date: candidate,
          textWithoutDate: _clean(
            input.replaceRange(tglMatch.start, tglMatch.end, ' '),
          ),
          wasExplicit: true,
        );
      }
    }

    if (_kemarin.hasMatch(input)) {
      return DateParseResult(
        date: now.subtract(const Duration(days: 1)),
        textWithoutDate: _clean(input.replaceAll(_kemarin, ' ')),
        wasExplicit: true,
      );
    }

    if (_hariIni.hasMatch(input)) {
      return DateParseResult(
        date: now,
        textWithoutDate: _clean(input.replaceAll(_hariIni, ' ')),
        wasExplicit: true,
      );
    }

    if (_lusa.hasMatch(input)) {
      return DateParseResult(
        date: now.add(const Duration(days: 2)),
        textWithoutDate: _clean(input.replaceAll(_lusa, ' ')),
        wasExplicit: true,
      );
    }

    if (_besok.hasMatch(input)) {
      return DateParseResult(
        date: now.add(const Duration(days: 1)),
        textWithoutDate: _clean(input.replaceAll(_besok, ' ')),
        wasExplicit: true,
      );
    }

    return DateParseResult(
      date: now,
      textWithoutDate: input.trim(),
      wasExplicit: false,
    );
  }

  static String _clean(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();
}

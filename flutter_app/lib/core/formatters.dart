import 'constants.dart';

class RupiahFormatter {
  static String format(int amount) {
    final isNegative = amount < 0;
    final digits = amount.abs().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      final posFromEnd = digits.length - i;
      buffer.write(digits[i]);
      if (posFromEnd > 1 && posFromEnd % 3 == 1) {
        buffer.write('.');
      }
    }
    return '${isNegative ? '-' : ''}Rp${buffer.toString()}';
  }

  static String formatSigned(int amount, String type) {
    final formatted = format(amount.abs());
    switch (type) {
      case TransactionTypes.income:
        return '+$formatted';
      case TransactionTypes.expense:
      default:
        return '-$formatted';
    }
  }

  static String formatCompact(int amount) {
    final absVal = amount.abs();
    final sign = amount < 0 ? '-' : '';
    if (absVal >= 1000000000) {
      final v = (absVal / 1000000000).toStringAsFixed(1).replaceAll('.', ',');
      return '${sign}Rp${_trimZeroDecimal(v)}M';
    }
    if (absVal >= 1000000) {
      final v = (absVal / 1000000).toStringAsFixed(1).replaceAll('.', ',');
      return '${sign}Rp${_trimZeroDecimal(v)}jt';
    }
    if (absVal >= 1000) {
      final v = (absVal / 1000).toStringAsFixed(1).replaceAll('.', ',');
      return '${sign}Rp${_trimZeroDecimal(v)}rb';
    }
    return '${sign}Rp$absVal';
  }

  static String _trimZeroDecimal(String value) {
    return value.endsWith(',0') ? value.substring(0, value.length - 2) : value;
  }
}

class DateFormatter {
  static const List<String> _monthsFull = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  static const List<String> _monthsShort = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  static String formatShortMonth(int month) {
    final idx = (month - 1).clamp(0, 11);
    return _monthsShort[idx];
  }

  static String formatShortDate(DateTime date) {
    return '${date.day} ${_monthsShort[date.month - 1]} ${date.year}';
  }

  static String formatMonthYear(DateTime date) {
    return '${_monthsFull[date.month - 1]} ${date.year}';
  }

  static String formatTime(DateTime date) {
    final hh = date.hour.toString().padLeft(2, '0');
    final mm = date.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  static String formatCsvDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    final hh = date.hour.toString().padLeft(2, '0');
    final mm = date.minute.toString().padLeft(2, '0');
    return '$y-$m-$d $hh:$mm';
  }

  static String formatFileDateStamp(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y$m$d';
  }

  static String formatRelativeDate(DateTime date, {DateTime? now}) {
    final ref = now ?? DateTime.now();
    final d1 = DateTime(date.year, date.month, date.day);
    final d0 = DateTime(ref.year, ref.month, ref.day);
    final diff = d1.difference(d0).inDays;
    if (diff == 0) return 'Hari ini';
    if (diff == -1) return 'Kemarin';
    if (diff == 1) return 'Besok';
    if (diff == 2) return 'Lusa';
    if (date.year == ref.year) {
      return '${date.day} ${_monthsShort[date.month - 1]}';
    }
    return formatShortDate(date);
  }

  static bool isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }
}

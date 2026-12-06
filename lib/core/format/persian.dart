import 'package:shamsi_date/shamsi_date.dart';

abstract final class Fa {
  static const _latin = '0123456789';
  static const _persian = '۰۱۲۳۴۵۶۷۸۹';
  static const _arabic = '٠١٢٣٤٥٦٧٨٩';
  static const tehranOffset = Duration(hours: 3, minutes: 30);
  static const _weekdays = ['دوشنبه', 'سه‌شنبه', 'چهارشنبه', 'پنجشنبه', 'جمعه', 'شنبه', 'یکشنبه'];
  static const _months = [
    'فروردین',
    'اردیبهشت',
    'خرداد',
    'تیر',
    'مرداد',
    'شهریور',
    'مهر',
    'آبان',
    'آذر',
    'دی',
    'بهمن',
    'اسفند',
  ];

  static String digits(Object? value) {
    final text = value?.toString() ?? '';
    final buffer = StringBuffer();
    for (final unit in text.runes) {
      final ch = String.fromCharCode(unit);
      final index = _latin.indexOf(ch);
      buffer.write(index >= 0 ? _persian[index] : ch);
    }
    return buffer.toString();
  }

  static String latinDigits(String text) {
    final buffer = StringBuffer();
    for (final unit in text.runes) {
      final ch = String.fromCharCode(unit);
      var index = _persian.indexOf(ch);
      if (index < 0) index = _arabic.indexOf(ch);
      buffer.write(index >= 0 ? _latin[index] : ch);
    }
    return buffer.toString();
  }

  static String number(int value) {
    final negative = value < 0;
    final raw = value.abs().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < raw.length; i++) {
      if (i > 0 && (raw.length - i) % 3 == 0) buffer.write('٬');
      buffer.write(raw[i]);
    }
    return '${negative ? '−' : ''}${digits(buffer.toString())}';
  }

  static String toman(int amount) => '${number(amount)} تومان';

  static String signedToman(int amount) => '${amount > 0 ? '+' : ''}${toman(amount)}';

  static String percentFromBps(int bps) {
    final whole = bps ~/ 100;
    final fraction = bps % 100;
    final text = fraction == 0
        ? '$whole'
        : '$whole.${fraction.toString().padLeft(2, '0').replaceAll(RegExp(r'0+$'), '')}';
    return '٪${digits(text)}';
  }

  static DateTime tehran(DateTime utc) => utc.toUtc().add(tehranOffset);

  static Jalali jalali(DateTime utc) {
    final t = tehran(utc);
    return Jalali.fromDateTime(DateTime(t.year, t.month, t.day));
  }

  static String date(DateTime? utc) {
    if (utc == null) return '—';
    final j = jalali(utc);
    return digits('${j.day} ${_months[j.month - 1]} ${j.year}');
  }

  static String shortDate(DateTime? utc) {
    if (utc == null) return '—';
    final j = jalali(utc);
    return digits('${j.day} ${_months[j.month - 1]}');
  }

  static String time(DateTime? utc) {
    if (utc == null) return '—';
    final t = tehran(utc);
    return digits('${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
  }

  static String dateTime(DateTime? utc) => utc == null ? '—' : '${date(utc)} — ${time(utc)}';

  static String weekday(DateTime? utc) {
    if (utc == null) return '';
    return _weekdays[tehran(utc).weekday - 1];
  }

  static String relative(DateTime? utc, {DateTime? now}) {
    if (utc == null) return '';
    final diff = (now ?? DateTime.now()).toUtc().difference(utc.toUtc());
    if (diff.isNegative) return dateTime(utc);
    if (diff.inMinutes < 1) return 'همین الان';
    if (diff.inHours < 1) return '${digits(diff.inMinutes)} دقیقه پیش';
    if (diff.inDays < 1) return '${digits(diff.inHours)} ساعت پیش';
    if (diff.inDays == 1) return 'دیروز';
    if (diff.inDays < 7) return '${digits(diff.inDays)} روز پیش';
    if (diff.inDays < 30) return '${digits(diff.inDays ~/ 7)} هفته پیش';
    return date(utc);
  }

  static String duration(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return digits(d.inHours > 0 ? '${d.inHours}:$m:$s' : '$m:$s');
  }
}

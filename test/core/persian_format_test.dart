import 'package:flutter_test/flutter_test.dart';
import 'package:killzone/core/format/persian.dart';

void main() {
  test('converts digits both ways', () {
    expect(Fa.digits('0912 123'), '۰۹۱۲ ۱۲۳');
    expect(Fa.latinDigits('۰۹۱۲٣٤'), '091234');
  });

  test('formats toman with Persian separators', () {
    expect(Fa.toman(480000), '۴۸۰٬۰۰۰ تومان');
    expect(Fa.number(1000), '۱٬۰۰۰');
    expect(Fa.number(999), '۹۹۹');
    expect(Fa.number(-30000), '−۳۰٬۰۰۰');
    expect(Fa.signedToman(450000), '+۴۵۰٬۰۰۰ تومان');
  });

  test('formats basis points as percent', () {
    expect(Fa.percentFromBps(1000), '٪۱۰');
    expect(Fa.percentFromBps(10000), '٪۱۰۰');
    expect(Fa.percentFromBps(1250), '٪۱۲.۵');
  });

  test('renders Jalali dates and Tehran time', () {
    final utc = DateTime.utc(2026, 12, 9, 17, 0);
    expect(Fa.date(utc), '۱۸ آذر ۱۴۰۵');
    expect(Fa.time(utc), '۲۰:۳۰');
    expect(Fa.weekday(utc), 'چهارشنبه');
  });

  test('relative times', () {
    final now = DateTime.utc(2026, 12, 6, 12);
    expect(Fa.relative(now.subtract(const Duration(minutes: 5)), now: now), '۵ دقیقه پیش');
    expect(Fa.relative(now.subtract(const Duration(hours: 2)), now: now), '۲ ساعت پیش');
    expect(Fa.relative(now.subtract(const Duration(days: 1, hours: 1)), now: now), 'دیروز');
  });
}

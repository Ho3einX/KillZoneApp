import 'package:flutter_test/flutter_test.dart';
import 'package:killzone/core/deeplink/deep_links.dart';

String? loc(String link) => DeepLinks.locationFor(Uri.parse(link));

void main() {
  group('custom scheme', () {
    test('rooms', () {
      expect(loc('killzone://room/42'), '/room/42');
      expect(loc('killzone://room/a1b2-c3_d4'), '/room/a1b2-c3_d4');
      expect(loc('killzone://room/42/lobby'), '/room/42/lobby');
      expect(loc('killzone://room/42/join'), '/room/42/lobby');
      expect(loc('killzone://room/42/results'), '/room/42/results');
      expect(loc('killzone://rooms'), '/rooms');
      expect(loc('killzone://room'), '/rooms');
    });

    test('settings and other screens', () {
      expect(loc('killzone://settings'), '/settings');
      expect(loc('killzone://SETTINGS'), '/settings');
      expect(loc('killzone://settings/'), '/settings');
      expect(loc('killzone://wallet'), '/wallet');
      expect(loc('killzone://deposit'), '/deposit');
      expect(loc('killzone://profile'), '/profile');
      expect(loc('killzone://edit-profile'), '/edit-profile');
      expect(loc('killzone://ranks'), '/ranks');
      expect(loc('killzone://invitations'), '/team-inbox');
      expect(loc('killzone://support/new'), '/support/new');
      expect(loc('killzone://ticket/7'), '/ticket/7');
      expect(loc('killzone://team/9'), '/team/9');
      expect(loc('killzone://player/u-1'), '/player/u-1');
      expect(loc('killzone://season/3'), '/season/3');
    });

    test('empty host, app prefix and bare scheme', () {
      expect(loc('killzone:///room/42'), '/room/42');
      expect(loc('killzone://app/room/42'), '/room/42');
      expect(loc('killzone://'), '/home');
      expect(loc('killzone://home'), '/home');
    });
  });

  group('App Links', () {
    test('only under /app on killzone.ir', () {
      expect(loc('https://killzone.ir/app/room/42'), '/room/42');
      expect(loc('https://www.killzone.ir/app/settings'), '/settings');
      expect(loc('https://KillZone.ir/app/room/42/lobby'), '/room/42/lobby');
      expect(loc('https://killzone.ir/app'), '/home');
      expect(loc('https://killzone.ir/room/42'), isNull);
      expect(loc('https://killzone.ir/'), isNull);
      expect(loc('https://evil.example/app/room/42'), isNull);
      expect(loc('https://killzone.ir.evil.example/app/room/42'), isNull);
    });
  });

  group('rejected', () {
    test('sign-in and boot screens', () {
      expect(loc('killzone://login'), isNull);
      expect(loc('killzone://otp?email=a@b.c'), isNull);
      expect(loc('killzone://register'), isNull);
      expect(loc('killzone://splash'), isNull);
    });

    test('unknown screens, bad ids and extra segments', () {
      expect(loc('killzone://admin'), isNull);
      expect(loc('killzone://room/a.b'), isNull);
      expect(loc('killzone://room/42/../../withdraw'), isNot('/withdraw/42'));
      expect(loc('killzone://room/42%2F..%2Fadmin'), isNull);
      expect(loc('killzone://room/42/lobby/x'), isNull);
      expect(loc('killzone://room/42/edit'), isNull);
      expect(loc('killzone://season/abc'), isNull);
      expect(loc('killzone://settings/x'), isNull);
      expect(loc('killzone://room/${'a' * 65}'), isNull);
      expect(loc('killzone://room/${'1' * 3000}'), isNull);
    });

    test('other schemes', () {
      expect(loc('javascript:alert(1)'), isNull);
      expect(loc('intent://room/42'), isNull);
      expect(loc('/room/42'), isNull);
    });

    test('query strings are dropped', () {
      expect(loc('killzone://room/42?redirect=/withdraw'), '/room/42');
    });
  });

  test('share links round-trip', () {
    expect(DeepLinks.room('42').toString(), 'https://killzone.ir/app/room/42');
    expect(DeepLinks.locationFor(DeepLinks.room('42')), '/room/42');
    expect(DeepLinks.locationFor(DeepLinks.team('9')), '/team/9');
    expect(DeepLinks.locationFor(DeepLinks.player('u1')), '/player/u1');
    expect(DeepLinks.locationFor(DeepLinks.web('settings')), '/settings');
  });
}

@Tags(['live'])
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:killzone/core/network/api_client.dart';
import 'package:killzone/core/storage/session_store.dart';
import 'package:killzone/data/repositories/auth_repository.dart';
import 'package:killzone/data/repositories/community_repository.dart';
import 'package:killzone/data/repositories/profile_repository.dart';
import 'package:killzone/data/repositories/rooms_repository.dart';
import 'package:killzone/data/repositories/teams_repository.dart';
import 'package:killzone/data/repositories/wallet_repository.dart';

final _baseUrl = Platform.environment['KZ_API_BASE_URL'] ?? 'http://127.0.0.1:8080/api/v1';
final _mailDir = Directory(Platform.environment['KZ_MAIL_DIR'] ?? '/workspace/work/mail');

class _MemoryStore implements SessionStore {
  AuthTokens? tokens;

  @override
  Future<void> clearTokens() async => tokens = null;

  @override
  Future<String> deviceId() async => 'live-smoke-device';

  @override
  Future<AuthTokens?> readTokens() async => tokens;

  @override
  Future<void> writeTokens(AuthTokens tokens) async => this.tokens = tokens;
}

String _decodeBody(String raw) {
  final split = raw.indexOf(RegExp(r'\r?\n\r?\n'));
  final headers = raw.substring(0, split);
  final body = raw.substring(split).trim();
  if (headers.toLowerCase().contains('content-transfer-encoding: base64')) {
    return utf8.decode(base64.decode(body.replaceAll(RegExp(r'\s'), '')));
  }
  return body;
}

Future<String> _readOtp(String email, DateTime after) async {
  for (var i = 0; i < 40; i++) {
    final files = _mailDir.listSync().whereType<File>().where((f) => f.path.endsWith('.eml')).toList()
      ..sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
    for (final file in files) {
      if (file.lastModifiedSync().isBefore(after)) break;
      final raw = file.readAsStringSync();
      if (!raw.contains('<$email>')) continue;
      final code = RegExp(r'\b(\d{6})\b').firstMatch(_decodeBody(raw))?.group(1);
      if (code != null) return code;
    }
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }
  throw StateError('No OTP mail for $email');
}

void main() {
  test('live smoke against the KILLZONE backend', () async {
    final store = _MemoryStore();
    final api = ApiClient(baseUrl: _baseUrl, store: store, onSessionExpired: (_) {});
    final auth = AuthRepository(api);
    final profile = ProfileRepository(api);
    final rooms = RoomsRepository(api);
    final wallet = WalletRepository(api);
    final notifications = NotificationsRepository(api);
    final tickets = TicketsRepository(api);
    final teams = TeamsRepository(api);

    final rnd = Random();
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final email = 'kz.smoke.$stamp@gmail.com';
    final results = <(String, bool, String)>[];

    Future<T?> step<T>(String name, Future<T> Function() run, String Function(T value) describe) async {
      try {
        final value = await run();
        results.add((name, true, describe(value)));
        return value;
      } catch (e) {
        results.add((name, false, '$e'));
        return null;
      }
    }

    final requestedAt = DateTime.now().subtract(const Duration(seconds: 2));
    await step('POST /auth/otp/request', () => auth.requestOtp(email), (d) => 'resend after ${d.inSeconds}s');
    final code = await step('OTP mail', () => _readOtp(email, requestedAt), (c) => 'code ${c.length} digits');
    if (code != null) {
      final verification = await step(
        'POST /auth/otp/verify',
        () => auth.verifyOtp(email, code),
        (v) => v is OtpRegistrationRequired ? 'registration required' : 'authenticated',
      );
      if (verification is OtpRegistrationRequired) {
        final digits = List.generate(9, (_) => rnd.nextInt(10)).join();
        await step(
          'POST /auth/register',
          () => auth.register(
            RegistrationInput(
              registrationToken: verification.registrationToken,
              codmUid: '7${List.generate(11, (_) => rnd.nextInt(10)).join()}',
              codmUsername: 'smoke$stamp'.substring(0, 16),
              phone: '09$digits',
              displayName: 'Smoke ${stamp % 100000}',
            ),
          ),
          (me) => 'user ${me.displayName}',
        );
      }
    }
    await step('GET /me', profile.me, (me) => '${me.email} score ${me.score}');
    final before = store.tokens?.refreshToken;
    await step('POST /auth/refresh', () async {
      final current = store.tokens;
      if (current == null) throw StateError('no session');
      final fresh = await api.auth.refresh(current);
      if (fresh == null || fresh.refreshToken == before) throw StateError('refresh token not rotated');
      return fresh;
    }, (t) => 'rotated, session ${t.sessionId}');
    await step('GET /me after refresh', profile.me, (me) => me.displayName);
    await step(
      'GET /rooms',
      () => rooms.rooms(const RoomFilter(), page: 1),
      (p) => '${p.items.length} rooms on page 1',
    );
    await step('GET /wallet', wallet.balance, (b) => 'available ${b.available} reserved ${b.reserved}');
    await step('GET /notifications', () => notifications.list(page: 1), (p) => '${p.items.length} notifications');
    await step('GET /tickets', () => tickets.tickets(page: 1), (p) => '${p.items.length} tickets');
    final categories = await step('GET /ticket-categories', tickets.categories, (c) => '${c.length} categories');
    if (categories != null && categories.isNotEmpty) {
      final created = await step(
        'POST /tickets',
        () => tickets.create(
          categoryId: categories.first.id,
          title: 'بررسی خودکار اتصال اپلیکیشن',
          body: 'این تیکت توسط آزمون دود اپلیکیشن KILLZONE ساخته شده است.',
          attachments: const [],
          idempotencyKey: randomToken(32),
        ),
        (r) => '${r.data.status} ${r.data.id}',
      );
      if (created != null) {
        await step('GET /tickets/{id}', () => tickets.ticket(created.data.id), (t) => '${t.messages.length} messages');
        await step('GET /tickets after create', () => tickets.tickets(page: 1), (p) => '${p.items.length} tickets');
      }
    }
    await step('GET /teams', teams.myTeams, (t) => '${t.length} teams');

    for (final (name, ok, detail) in results) {
      stdout.writeln('${ok ? 'PASS' : 'FAIL'}  $name  —  $detail');
    }
    expect(results.where((r) => !r.$2).map((r) => r.$1), isEmpty);
  }, timeout: const Timeout(Duration(minutes: 2)));
}

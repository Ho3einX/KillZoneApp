import 'package:dio/dio.dart';
import 'package:killzone/core/storage/session_store.dart';

import 'fake_adapter.dart';
import 'home_fixtures.dart';

const trioTicketId = 'a42c501d-4921-4f4a-80d2-3ca0a4460466';

MemorySessionStore signedInStore() => MemorySessionStore(
  AuthTokens(
    accessToken: 'access',
    refreshToken: 'refresh',
    sessionId: 's1',
    accessExpiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
  ),
);

/// An open ticket whose first message has two pictures and the support reply
/// one more: three pictures in the ticket.
Map<String, Object?> ticketWithImagesJson() => {
  'id': trioTicketId,
  'title': 'رسید واریز ثبت نشده',
  'category': {'id': 1, 'code': 'financial', 'name': 'مالی'},
  'status': 'open',
  'status_label': 'باز',
  'created_at': 'Sun 2026-12-06 2:22 AM (UTC+03:30)',
  'updated_at': 'Sun 2026-12-06 2:22 AM (UTC+03:30)',
  'closed_at': null,
  'messages': [
    {
      'id': 1,
      'author': 'user',
      'body': 'سلام، رسید واریز را پیوست کردم.',
      'attachments': ['f-1', 'f-2'],
      'created_at': 'Sun 2026-12-06 2:22 AM (UTC+03:30)',
    },
    {
      'id': 2,
      'author': 'support',
      'body': 'این تصویر را بررسی کنید.',
      'attachments': [
        {'id': 'f-3'},
      ],
      'created_at': 'Sun 2026-12-06 2:25 AM (UTC+03:30)',
    },
  ],
};

ResponseBody ticketHandler(RequestOptions o) {
  if (o.path.endsWith('/tickets/$trioTicketId')) return jsonBody(200, ok(ticketWithImagesJson()));
  return homeHandler(o);
}

Map<String, Object?> _ledger(int id, String type, String label, int amount, String direction) => {
  'id': id,
  'type': type,
  'type_label': label,
  'bucket': 'available',
  'amount': amount,
  'direction': direction,
  'balance_after': 0,
  'status': 'posted',
  'description': 'تراکنش آزمایشی',
  'created_at': 'Sun 2026-12-06 2:22 AM (UTC+03:30)',
};

/// Wallet screen fixtures: balance, a short ledger, empty requests.
ResponseBody walletHandler(RequestOptions o) {
  final p = o.path;
  if (p.endsWith('/wallet')) {
    return jsonBody(200, ok({'available': 1250000, 'reserved': 50000, 'total': 1300000}));
  }
  if (p.endsWith('/wallet/transactions')) {
    return jsonBody(
      200,
      ok({
        'items': [
          _ledger(1, 'deposit', 'واریز', 500000, 'credit'),
          _ledger(2, 'room_entry_fee', 'ورودی روم', 20000, 'debit'),
          _ledger(3, 'prize', 'جایزه', 150000, 'credit'),
        ],
        'pagination': {'page': 1, 'per_page': 20, 'total': 3, 'total_pages': 1},
      }),
    );
  }
  return homeHandler(o);
}

/// `GET /home` with a row of story banners under the profile.
Map<String, Object?> homeWithBannersJson({int balance = 1250000}) => {
  ...homeJson(balance: balance),
  'banners': [
    for (final (i, t) in ['تورنمنت', 'جایزه', 'روم ویژه', 'کیف پول', 'رتبه‌ها'].indexed)
      {
        'id': 'b-$i',
        'title': t,
        'description': null,
        'image_file_id': null,
        'action': {'type': 'internal_screen', 'value': 'wallet'},
      },
  ],
};

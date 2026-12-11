/// Deep links into the app: which outside URLs open which screen.
///
/// Two forms are accepted, both mapping onto the same in-app routes:
///
/// * Custom scheme: `killzone://room/42`, `killzone://settings`
///   (`killzone:///room/42` and `killzone://app/room/42` work too).
/// * Android App Links: `https://killzone.ir/app/room/42`,
///   `https://www.killzone.ir/app/settings`. Only paths under `/app` belong to
///   the app, so the rest of the website keeps opening in the browser.
///
/// Only the screens listed in [locationFor] can be reached. Sign-in screens,
/// the splash screen and query strings are never taken from a link, so a link
/// cannot pre-fill a form or skip a step. See docs/DEEP_LINKS.md.
abstract final class DeepLinks {
  static const scheme = 'killzone';
  static const webHost = 'killzone.ir';
  static const webHosts = {'killzone.ir', 'www.killzone.ir'};

  /// Path prefix the App Links own on [webHost].
  static const webPrefix = 'app';

  /// Longest link accepted; anything longer is ignored.
  static const maxLength = 2048;

  /// Bottom-bar tabs: opened with `go` (switch tab) rather than `push`.
  static const tabs = {'/home', '/rooms', '/leaderboard', '/wallet', '/notifications', '/profile'};

  /// Screens without an id, reachable as `killzone://<name>`.
  static const _simple = {
    'home',
    'rooms',
    'leaderboard',
    'wallet',
    'notifications',
    'profile',
    'my-rooms',
    'tournaments',
    'deposit',
    'withdraw',
    'bank-card',
    'edit-profile',
    'privacy',
    'settings',
    'match-history',
    'ranks',
    'support',
    'teams',
    'team-inbox',
  };

  /// Friendlier names for some screens.
  static const _aliases = {
    'room': 'rooms',
    'tournament': 'tournaments',
    'ranking': 'leaderboard',
    'rankings': 'leaderboard',
    'invitations': 'team-inbox',
    'invites': 'team-inbox',
    'tickets': 'support',
    'history': 'match-history',
  };

  static final _id = RegExp(r'^[A-Za-z0-9_-]{1,64}$');
  static final _number = RegExp(r'^\d{1,9}$');

  /// The in-app location [uri] opens, or null when it is not a KILLZONE link
  /// or names no screen the app lets a link open.
  static String? locationFor(Uri uri) {
    if (uri.toString().length > maxLength) return null;
    final scheme = uri.scheme.toLowerCase();
    List<String> segments;
    if (scheme == DeepLinks.scheme) {
      // killzone://room/42 parses "room" as the host.
      segments = [if (uri.host.isNotEmpty) uri.host, ...uri.pathSegments];
      if (segments.isNotEmpty && segments.first.toLowerCase() == webPrefix) segments = segments.sublist(1);
    } else if ((scheme == 'https' || scheme == 'http') && webHosts.contains(uri.host.toLowerCase())) {
      segments = uri.pathSegments;
      if (segments.isEmpty || segments.first.toLowerCase() != webPrefix) return null;
      segments = segments.sublist(1);
    } else {
      return null;
    }
    segments = [
      for (final s in segments)
        if (s.isNotEmpty) s,
    ];
    return _route(segments);
  }

  static String? _route(List<String> s) {
    if (s.isEmpty) return '/home';
    final head = s.first.toLowerCase();
    final id = s.length > 1 ? s[1] : null;
    final validId = id != null && _id.hasMatch(id);

    switch (head) {
      case 'room' when validId:
        if (s.length == 2) return '/room/$id';
        if (s.length == 3) {
          return switch (s[2].toLowerCase()) {
            'lobby' || 'join' => '/room/$id/lobby',
            'results' => '/room/$id/results',
            _ => null,
          };
        }
        return null;
      case 'team' when validId && s.length == 2:
        return '/team/$id';
      case 'ticket' when validId && s.length == 2:
        return '/ticket/$id';
      case 'player' when validId && s.length == 2:
        return '/player/$id';
      case 'season' when id != null && _number.hasMatch(id) && s.length == 2:
        return '/season/$id';
      case 'support' when s.length == 2 && id!.toLowerCase() == 'new':
        return '/support/new';
    }

    if (s.length != 1) return null;
    final name = _aliases[head] ?? head;
    return _simple.contains(name) ? '/$name' : null;
  }

  /// Share link for a room: `https://killzone.ir/app/room/<id>`.
  static Uri room(String roomId) => web('room/$roomId');

  /// Share link for a team: `https://killzone.ir/app/team/<id>`.
  static Uri team(String teamId) => web('team/$teamId');

  /// Share link for a player profile: `https://killzone.ir/app/player/<id>`.
  static Uri player(String userId) => web('player/$userId');

  /// App Link for [path] (no leading slash), e.g. `web('settings')`.
  static Uri web(String path) => Uri.https(webHost, '/$webPrefix/$path');
}

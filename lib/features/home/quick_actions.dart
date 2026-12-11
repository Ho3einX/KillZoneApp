import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format/persian.dart';
import '../../ui/icons.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/glass.dart' show CountBadge;
import 'brand_bar.dart';

/// One shortcut in [HomeQuickActions].
typedef HomeQuickAction = ({String id, IconData icon, String label, Color color, String route});

/// Shortcuts under the home profile panel, in reading order (right to left).
const homeQuickActions = <HomeQuickAction>[
  (id: 'team', icon: KzIcons.users, label: 'تیم من', color: KzColors.blueLight, route: '/teams'),
  (id: 'support', icon: KzIcons.lifeBuoy, label: 'پشتیبانی', color: KzColors.mint, route: '/support'),
  (id: 'invitations', icon: KzIcons.userPlus, label: 'دعوت‌های تیمی', color: KzColors.gold, route: '/team-inbox'),
];

/// Key of a quick action tile, for tests.
ValueKey<String> homeQuickActionKey(String id) => ValueKey('home-quick-$id');

/// A row of round, colour-tinted shortcut buttons with labels under them. The invitations tile carries the
/// number of pending team invitations.
class HomeQuickActions extends ConsumerWidget {
  const HomeQuickActions({super.key});

  /// Diameter of each round button.
  static const circle = 58.0;

  /// Height of a button with its label.
  static const height = 88.0;
  static const gap = 8.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final invites = ref.watch(pendingInvitationsProvider.select((v) => v.value?.length ?? 0));
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Row(
        children: [
          for (var i = 0; i < homeQuickActions.length; i++) ...[
            if (i > 0) const SizedBox(width: gap),
            Expanded(
              child: _QuickTile(
                action: homeQuickActions[i],
                badge: homeQuickActions[i].id == 'invitations' ? invites : 0,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({required this.action, required this.badge});

  final HomeQuickAction action;
  final int badge;

  @override
  Widget build(BuildContext context) {
    final label = badge > 0 ? '${action.label}، ${Fa.number(badge)} مورد جدید' : action.label;
    const d = HomeQuickActions.circle;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        key: homeQuickActionKey(action.id),
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          context.push(action.route);
        },
        child: SizedBox(
          height: HomeQuickActions.height,
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: d,
                    height: d,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        center: const Alignment(0, -0.4),
                        radius: 0.9,
                        colors: [action.color.withValues(alpha: 0.30), action.color.withValues(alpha: 0.06)],
                      ),
                      border: Border.all(color: action.color.withValues(alpha: 0.45), width: 1),
                      boxShadow: [
                        BoxShadow(
                          color: action.color.withValues(alpha: 0.22),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: Icon(action.icon, size: 26, color: action.color),
                  ),
                  if (badge > 0) PositionedDirectional(top: -2, end: -2, child: CountBadge(count: badge)),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                action.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: KzText.small.copyWith(color: KzColors.text, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

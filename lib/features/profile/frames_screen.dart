import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/format/persian.dart';
import '../../core/network/api_exception.dart';
import '../../data/models/avatar_frame.dart';
import '../../ui/icons.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/header.dart';
import '../../ui/widgets/media.dart';
import '../../ui/widgets/states.dart';
import '../home/home_screen.dart' show homeProvider;
import 'profile_providers.dart';

const framesRoute = '/frames';

/// Key of a frame tile (`auto`, `none` or a frame key), for tests.
ValueKey<String> frameTileKey(String id) => ValueKey('frame-tile-$id');

/// Pick the frame other players see around your avatar. Frames unlock with
/// rank; locked ones show the rank that opens them.
class FramesScreen extends ConsumerStatefulWidget {
  const FramesScreen({super.key});

  @override
  ConsumerState<FramesScreen> createState() => _FramesScreenState();
}

class _FramesScreenState extends ConsumerState<FramesScreen> {
  /// The choice being saved, shown in the preview straight away.
  String? _pending;

  Future<void> _choose(AvatarFrames data, String choice) async {
    if (_pending != null || choice == data.choice) return;
    unawaited(HapticFeedback.selectionClick());
    setState(() => _pending = choice);
    try {
      final res = await ref.read(profileRepositoryProvider).setFrame(choice);
      ref.invalidate(myFramesProvider);
      ref.invalidate(meProvider);
      ref.invalidate(homeProvider);
      await ref.read(myFramesProvider.future);
      if (mounted) context.showSuccess(res.message);
    } on ApiException catch (e) {
      if (mounted) context.showError(e);
    } finally {
      if (mounted) setState(() => _pending = null);
    }
  }

  /// The frame a choice shows: auto picks what the server reports for auto.
  static String? _shown(AvatarFrames data, String choice) => switch (choice) {
    AvatarFrames.none => null,
    AvatarFrames.auto => _autoFrame(data),
    _ => choice,
  };

  /// The automatic pick, mirroring the backend: the highest-tier unlocked frame.
  static String? _autoFrame(AvatarFrames data) {
    AvatarFrameItem? best;
    for (final f in data.items) {
      if (f.unlocked && (best == null || f.unlockTier.order >= best.unlockTier.order)) best = f;
    }
    return best?.key;
  }

  @override
  Widget build(BuildContext context) {
    final frames = ref.watch(myFramesProvider);
    final avatar = ref.watch(meProvider.select((v) => v.value?.avatar)) ?? 'avatar_01';
    return KzScaffold(
      body: Column(
        children: [
          const KzHeader(title: 'قاب آواتار'),
          Expanded(
            child: switch (frames) {
              AsyncValue(:final value?) => _body(value, avatar),
              AsyncError(:final error) => Center(
                child: ErrorView(error: error, onRetry: () => ref.invalidate(myFramesProvider)),
              ),
              _ => const LoadingView(),
            },
          ),
        ],
      ),
    );
  }

  Widget _body(AvatarFrames data, String avatar) {
    final choice = _pending ?? data.choice;
    final preview = _pending != null ? _shown(data, choice) : data.current;
    final tier = data.tier?.name;
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: GlassCard(
              strong: true,
              tint: GlassTint.blue,
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
              child: Column(
                children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: FramedAvatar(
                      key: ValueKey('frames-preview-$preview'),
                      avatarKey: avatar,
                      frameKey: preview,
                      size: 156,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(_previewName(data, preview), style: KzText.headline),
                  const SizedBox(height: 4),
                  Text(
                    tier == null
                        ? 'با بالا رفتن رتبه، قاب‌های تازه باز می‌شوند.'
                        : 'رتبهٔ شما: $tier، ${Fa.number(data.unlockedCount)} از ${Fa.number(data.items.length)} قاب باز است',
                    style: KzText.small,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 2),
                  Text('بازیکنان دیگر این قاب را دور آواتار شما می‌بینند.', style: KzText.caption),
                ],
              ),
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SectionTitle('انتخاب قاب', dotColor: KzColors.gold)),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 128,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.74,
            ),
            delegate: SliverChildListDelegate([
              _FrameTile(
                id: AvatarFrames.auto,
                avatar: avatar,
                frame: _autoFrame(data),
                title: 'خودکار',
                subtitle: 'بهترین قاب رتبه',
                selected: choice == AvatarFrames.auto,
                busy: _pending == AvatarFrames.auto,
                onTap: () => _choose(data, AvatarFrames.auto),
              ),
              _FrameTile(
                id: AvatarFrames.none,
                avatar: avatar,
                frame: null,
                title: 'بدون قاب',
                subtitle: 'فقط آواتار',
                selected: choice == AvatarFrames.none,
                busy: _pending == AvatarFrames.none,
                onTap: () => _choose(data, AvatarFrames.none),
              ),
              for (final f in data.items)
                _FrameTile(
                  id: f.key,
                  avatar: avatar,
                  frame: f.key,
                  title: f.name,
                  subtitle: f.unlocked
                      ? (f.animated ? 'متحرک' : 'ثابت')
                      : 'رتبهٔ ${f.unlockTier.name ?? Fa.number(f.unlockTier.order)}',
                  animated: f.animated,
                  locked: !f.unlocked,
                  selected: choice == f.key,
                  busy: _pending == f.key,
                  onTap: f.unlocked ? () => _choose(data, f.key) : () => context.showInfo(_lockedMessage(f)),
                ),
            ]),
          ),
        ),
      ],
    );
  }

  static String _lockedMessage(AvatarFrameItem f) {
    final t = f.unlockTier;
    final name = t.name ?? 'ردهٔ ${Fa.number(t.order)}';
    final score = t.minScore == null ? '' : ' (${Fa.number(t.minScore!)} امتیاز)';
    return '«${f.name}» با رسیدن به رتبهٔ $name$score باز می‌شود.';
  }

  static String _previewName(AvatarFrames data, String? key) {
    if (key == null) return 'بدون قاب';
    for (final f in data.items) {
      if (f.key == key) return f.name;
    }
    return 'قاب';
  }
}

class _FrameTile extends StatelessWidget {
  const _FrameTile({
    required this.id,
    required this.avatar,
    required this.frame,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.busy,
    required this.onTap,
    this.animated = false,
    this.locked = false,
  });

  final String id;
  final String avatar;
  final String? frame;
  final String title;
  final String subtitle;
  final bool animated;
  final bool locked;
  final bool selected;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '$title، $subtitle${locked ? '، قفل' : ''}',
      excludeSemantics: true,
      child: GestureDetector(
        key: frameTileKey(id),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: GlassCard(
          padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
          borderColor: selected ? KzColors.gold : null,
          tint: selected ? GlassTint.gold : GlassTint.none,
          child: Column(
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, c) {
                    final s = c.biggest.shortestSide;
                    return Stack(
                      alignment: Alignment.center,
                      children: [
                        Opacity(
                          opacity: locked ? 0.38 : 1,
                          child: FramedAvatar(avatarKey: avatar, frameKey: frame, size: frame == null ? s * 0.7 : s),
                        ),
                        if (locked)
                          Container(
                            width: 30,
                            height: 30,
                            decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xCC0A0A0A)),
                            child: const Icon(KzIcons.lock, size: 16, color: KzColors.text),
                          ),
                        if (busy)
                          const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2)),
                        if (selected && !busy)
                          const PositionedDirectional(
                            top: 0,
                            end: 0,
                            child: Icon(KzIcons.circleCheck, size: 18, color: KzColors.gold),
                          ),
                        if (animated && !locked)
                          PositionedDirectional(
                            top: 0,
                            start: 0,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                              decoration: BoxDecoration(
                                color: KzColors.blue.withValues(alpha: 0.85),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'متحرک',
                                style: KzText.caption.copyWith(color: Colors.white, fontSize: 9, height: 1.4),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 6),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: KzText.small.copyWith(color: KzColors.text, fontWeight: FontWeight.w700),
              ),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: KzText.caption.copyWith(color: locked ? KzColors.amber : KzColors.textMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

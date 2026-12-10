import 'package:material_ui/material_ui.dart';

import '../../core/format/persian.dart';
import '../icons.dart';
import '../theme.dart';

/// One picture shown by [KzImageViewer].
class KzViewerImage {
  const KzViewerImage({required this.image, this.heroTag});

  /// The picture, or null when it cannot be loaded here (offline, signed
  /// out, no API configured): a placeholder is shown instead.
  ///
  /// Private files should come from `privateFileImageProvider` so they stay
  /// in memory only and carry the auth header.
  final ImageProvider? image;

  /// Tag shared with the thumbnail for the Hero flight; null for none. Must be
  /// unique among the thumbnails on the opening screen.
  final Object? heroTag;
}

/// Opens [images] full screen at [initialIndex].
Future<void> showKzImageViewer(BuildContext context, {required List<KzViewerImage> images, int initialIndex = 0}) {
  assert(images.isNotEmpty);
  return Navigator.of(context).push(
    PageRouteBuilder<void>(
      opaque: false,
      barrierColor: Colors.transparent,
      barrierDismissible: false,
      transitionDuration: const Duration(milliseconds: 260),
      reverseTransitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (_, _, _) => KzImageViewer(images: images, initialIndex: initialIndex),
      transitionsBuilder: (_, animation, _, child) => FadeTransition(opacity: animation, child: child),
    ),
  );
}

/// Full-screen picture viewer: pinch and double-tap zoom, pan, swipe between
/// pictures, swipe down (or the close button) to dismiss, and a Persian
/// «۲ از ۵» counter.
///
/// The pages follow the ambient text direction, so in RTL the next picture
/// comes in from the left, like turning a page in a Persian book.
class KzImageViewer extends StatefulWidget {
  const KzImageViewer({super.key, required this.images, this.initialIndex = 0});

  static const closeKey = ValueKey('image-viewer-close');
  static const counterKey = ValueKey('image-viewer-counter');
  static const pagesKey = ValueKey('image-viewer-pages');

  /// Double-tap zoom level.
  static const doubleTapScale = 2.5;
  static const maxScale = 5.0;

  final List<KzViewerImage> images;
  final int initialIndex;

  @override
  State<KzImageViewer> createState() => _KzImageViewerState();
}

class _KzImageViewerState extends State<KzImageViewer> with SingleTickerProviderStateMixin {
  late final PageController _pages;
  late final List<TransformationController> _zoom;
  late final AnimationController _settle;
  late int _index;
  bool _zoomed = false;
  double _dragY = 0;
  Animation<double>? _settleAnim;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, widget.images.length - 1);
    _pages = PageController(initialPage: _index);
    _zoom = [for (final _ in widget.images) TransformationController()];
    _settle = AnimationController(vsync: this, duration: const Duration(milliseconds: 180))
      ..addListener(() {
        final a = _settleAnim;
        if (a != null) setState(() => _dragY = a.value);
      });
  }

  @override
  void dispose() {
    _pages.dispose();
    for (final c in _zoom) {
      c.dispose();
    }
    _settle.dispose();
    super.dispose();
  }

  void _onPageChanged(int i) {
    // Leaving a page puts its zoom back, so coming back shows it whole.
    for (var j = 0; j < _zoom.length; j++) {
      if (j != i) _zoom[j].value = Matrix4.identity();
    }
    setState(() {
      _index = i;
      _zoomed = false;
    });
  }

  void _onZoomChanged(bool zoomed) {
    if (zoomed != _zoomed) setState(() => _zoomed = zoomed);
  }

  void _close() => Navigator.of(context).maybePop();

  void _onDragUpdate(DragUpdateDetails d) {
    _settle.stop();
    setState(() => _dragY += d.delta.dy);
  }

  void _onDragEnd(DragEndDetails d) {
    final v = d.primaryVelocity ?? 0;
    if (_dragY.abs() > 120 || v.abs() > 900) {
      _close();
      return;
    }
    _settleAnim = Tween<double>(begin: _dragY, end: 0).animate(CurvedAnimation(parent: _settle, curve: Curves.easeOut));
    _settle.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    final progress = (_dragY.abs() / (height * 0.4)).clamp(0.0, 1.0);
    final count = widget.images.length;
    final padding = MediaQuery.paddingOf(context);
    return Material(
      type: MaterialType.transparency,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: Colors.black.withValues(alpha: 0.96 * (1 - progress * 0.7))),
          GestureDetector(
            behavior: HitTestBehavior.translucent,
            onVerticalDragUpdate: _zoomed ? null : _onDragUpdate,
            onVerticalDragEnd: _zoomed ? null : _onDragEnd,
            child: Transform.translate(
              offset: Offset(0, _dragY),
              child: Transform.scale(
                scale: 1 - progress * 0.15,
                child: PageView.builder(
                  key: KzImageViewer.pagesKey,
                  controller: _pages,
                  itemCount: count,
                  physics: _zoomed ? const NeverScrollableScrollPhysics() : const PageScrollPhysics(),
                  onPageChanged: _onPageChanged,
                  itemBuilder: (context, i) =>
                      _ZoomablePage(image: widget.images[i], controller: _zoom[i], onZoomChanged: _onZoomChanged),
                ),
              ),
            ),
          ),
          Positioned(
            top: padding.top + 8,
            left: 12,
            right: 12,
            child: Opacity(
              opacity: 1 - progress,
              child: Row(
                children: [
                  if (count > 1)
                    Container(
                      key: KzImageViewer.counterKey,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0x99000000),
                        borderRadius: BorderRadius.circular(KzRadius.pill),
                        border: Border.all(color: KzColors.edge, width: 0.75),
                      ),
                      child: Text(
                        '${Fa.digits(_index + 1)} از ${Fa.digits(count)}',
                        style: KzText.small.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
                      ),
                    ),
                  const Spacer(),
                  Semantics(
                    button: true,
                    label: 'بستن',
                    child: GestureDetector(
                      key: KzImageViewer.closeKey,
                      behavior: HitTestBehavior.opaque,
                      onTap: _close,
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0x99000000),
                          border: Border.all(color: KzColors.edge, width: 0.75),
                        ),
                        child: const Icon(KzIcons.x, color: Colors.white, size: 20),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ZoomablePage extends StatefulWidget {
  const _ZoomablePage({required this.image, required this.controller, required this.onZoomChanged});

  final KzViewerImage image;
  final TransformationController controller;
  final ValueChanged<bool> onZoomChanged;

  @override
  State<_ZoomablePage> createState() => _ZoomablePageState();
}

class _ZoomablePageState extends State<_ZoomablePage> with SingleTickerProviderStateMixin {
  late final AnimationController _anim;
  Animation<Matrix4>? _tween;
  Offset _tapAt = Offset.zero;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 220))
      ..addListener(() {
        final t = _tween;
        if (t != null) widget.controller.value = t.value;
      });
    widget.controller.addListener(_report);
  }

  @override
  void didUpdateWidget(_ZoomablePage old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_report);
      widget.controller.addListener(_report);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_report);
    _anim.dispose();
    super.dispose();
  }

  double get _scale => widget.controller.value.getMaxScaleOnAxis();

  void _report() => widget.onZoomChanged(_scale > 1.01);

  void _onDoubleTap() {
    final Matrix4 end;
    if (_scale > 1.01) {
      end = Matrix4.identity();
    } else {
      const s = KzImageViewer.doubleTapScale;
      end = Matrix4.identity()
        ..translateByDouble(-_tapAt.dx * (s - 1), -_tapAt.dy * (s - 1), 0, 1)
        ..scaleByDouble(s, s, 1, 1);
    }
    _tween = Matrix4Tween(
      begin: widget.controller.value,
      end: end,
    ).animate(CurvedAnimation(parent: _anim, curve: Curves.easeOutCubic));
    _anim.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final provider = widget.image.image;
    Widget picture = provider == null
        ? const _Placeholder()
        : Image(
            image: provider,
            fit: BoxFit.contain,
            gaplessPlayback: true,
            filterQuality: FilterQuality.medium,
            frameBuilder: (_, child, frame, wasSync) =>
                wasSync || frame != null ? child : const Center(child: CircularProgressIndicator(strokeWidth: 2)),
            errorBuilder: (_, _, _) => const _Placeholder(),
          );
    final tag = widget.image.heroTag;
    if (tag != null) picture = Hero(tag: tag, child: picture);
    return GestureDetector(
      onDoubleTapDown: (d) => _tapAt = d.localPosition,
      onDoubleTap: _onDoubleTap,
      child: InteractiveViewer(
        transformationController: widget.controller,
        minScale: 1,
        maxScale: KzImageViewer.maxScale,
        clipBehavior: Clip.none,
        child: SizedBox.expand(child: picture),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder();

  @override
  Widget build(BuildContext context) => const Center(child: Icon(KzIcons.image, size: 72, color: KzColors.textMuted));
}

import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import '../../ui/theme.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/header.dart';
import '../../ui/widgets/media.dart';
import '../../ui/icons.dart';

class AuthLayout extends StatelessWidget {
  const AuthLayout({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
    required this.onSubmit,
    required this.busy,
    this.tabLabel,
    this.showBack = false,
    this.canSubmit = true,
    this.centered = false,
    this.showLogo = false,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;
  final VoidCallback onSubmit;
  final bool busy;
  final String? tabLabel;
  final bool showBack;
  final bool canSubmit;
  final bool centered;
  final bool showLogo;

  @override
  Widget build(BuildContext context) {
    return KzScaffold(
      body: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (tabLabel != null) _AuthTab(label: tabLabel!),
                if (showBack)
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: Align(alignment: AlignmentDirectional.centerStart, child: KzBackButton()),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 36, 24, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (showLogo) ...[const Center(child: KzLogo(size: 104)), const SizedBox(height: 14)],
                      if (!centered)
                        Text(
                          'KILLZONE',
                          textAlign: TextAlign.center,
                          textDirection: TextDirection.ltr,
                          style: KzText.caption.copyWith(
                            color: KzColors.link,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 4,
                            fontSize: 12,
                          ),
                        ),
                      const SizedBox(height: 8),
                      Text(title, textAlign: TextAlign.center, style: KzText.display.copyWith(fontSize: 30)),
                      const SizedBox(height: 8),
                      Text(subtitle, textAlign: TextAlign.center, style: KzText.label),
                      const SizedBox(height: 32),
                      ...children,
                    ],
                  ),
                ),
                const Spacer(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: SubmitFab(onPressed: canSubmit ? onSubmit : null, busy: busy),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AuthTab extends StatelessWidget {
  const _AuthTab({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64,
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: KzColors.edgeSoft)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Row(
        children: [
          Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(label, style: KzText.headline),
              const SizedBox(height: 10),
              Container(
                width: 108,
                height: 4,
                decoration: BoxDecoration(gradient: KzColors.blueGradient, borderRadius: BorderRadius.circular(2)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class SubmitFab extends StatelessWidget {
  const SubmitFab({super.key, required this.onPressed, required this.busy});

  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    return Semantics(
      button: true,
      enabled: enabled,
      label: 'ادامه',
      child: GestureDetector(
        onTap: enabled ? onPressed : null,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 150),
          opacity: enabled || busy ? 1 : 0.5,
          child: Container(
            width: 60,
            height: 60,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: KzColors.blueGradient,
              boxShadow: [BoxShadow(color: Color(0x660E58FA), blurRadius: 18, offset: Offset(0, 6))],
            ),
            alignment: Alignment.center,
            child: busy
                ? const SizedBox.square(dimension: 24, child: FCircularProgress(size: FCircularProgressSizeVariant.sm))
                : const DirectionalIcon(KzIcons.chevronRight, color: Colors.white, size: 26),
          ),
        ),
      ),
    );
  }
}

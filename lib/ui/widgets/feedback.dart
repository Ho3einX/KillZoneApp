import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'buttons.dart';
import 'states.dart';
import '../icons.dart';

extension KzFeedback on BuildContext {
  void showSuccess(String message) => _toast(message, KzIcons.circleCheck, KzColors.mint);

  void showError(Object error) => _toast(errorMessage(error), KzIcons.circleAlert, KzColors.redLight);

  void showInfo(String message) => _toast(message, KzIcons.info, KzColors.link);

  void _toast(String message, IconData icon, Color color) {
    if (!mounted || message.isEmpty) return;
    showFToast(
      context: this,
      alignment: FToastAlignment.bottomCenter,
      swipeToDismiss: const [AxisDirection.left, AxisDirection.right],
      dismissThreshold: 0.25,
      icon: Icon(icon, color: color, size: 18),
      title: Text(message, style: KzText.body),
      duration: const Duration(seconds: 4),
    );
  }
}

Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final result = await showFDialog<bool>(
    context: context,
    builder: (context, style, animation) => FDialog(
      animation: animation,
      builder: (context, style) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: KzText.headline),
              const SizedBox(height: 8),
              Text(message, style: KzText.bodyRegular),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: KzButton(
                      label: confirmLabel,
                      variant: destructive ? KzButtonVariant.danger : KzButtonVariant.primary,
                      size: KzButtonSize.small,
                      onPressed: () => Navigator.of(context).pop(true),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: KzButton(
                      label: 'انصراف',
                      variant: KzButtonVariant.glass,
                      size: KzButtonSize.small,
                      onPressed: () => Navigator.of(context).pop(false),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
  return result ?? false;
}

Future<T?> showKzSheet<T>(BuildContext context, {required WidgetBuilder builder}) {
  return showFSheet<T>(
    context: context,
    side: FLayout.btt,
    useRootNavigator: true,
    mainAxisMaxRatio: 0.92,
    builder: (context) => Directionality(
      textDirection: TextDirection.rtl,
      child: KzSheetFrame(child: builder(context)),
    ),
  );
}

class KzSheetFrame extends StatelessWidget {
  const KzSheetFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF141416),
        borderRadius: BorderRadius.vertical(top: Radius.circular(KzRadius.hero)),
        border: Border(top: BorderSide(color: KzColors.edge, width: 0.75)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              margin: const EdgeInsets.only(top: 10, bottom: 4),
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: const Color(0x40FFFFFF), borderRadius: BorderRadius.circular(2)),
            ),
            Flexible(
              child: SingleChildScrollView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                child: child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

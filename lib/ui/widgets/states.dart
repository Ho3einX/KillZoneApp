import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/network/api_exception.dart';
import '../../core/network/error_messages.dart';
import '../theme.dart';
import 'buttons.dart';
import '../icons.dart';

String errorMessage(Object error) => error is ApiException ? error.message : ErrorMessages.unknown;

class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.padding = const EdgeInsets.all(48)});

  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: padding,
    child: const Center(child: FCircularProgress(semanticsLabel: 'در حال بارگذاری')),
  );
}

class MessageView extends StatelessWidget {
  const MessageView({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
    this.iconColor = KzColors.textMuted,
  });

  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: KzColors.glassGradient,
              border: Border.all(color: KzColors.edge, width: 0.75),
            ),
            child: Icon(icon, color: iconColor, size: 28),
          ),
          const SizedBox(height: 16),
          Text(title, style: KzText.bodyStrong, textAlign: TextAlign.center),
          if (message != null) ...[
            const SizedBox(height: 6),
            Text(message!, style: KzText.bodyRegular, textAlign: TextAlign.center),
          ],
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 20),
            KzButton(
              label: actionLabel!,
              onPressed: onAction,
              variant: KzButtonVariant.glass,
              size: KzButtonSize.small,
              expand: false,
            ),
          ],
        ],
      ),
    );
  }
}

class EmptyView extends StatelessWidget {
  const EmptyView({
    super.key,
    required this.title,
    this.message,
    this.icon = KzIcons.inbox,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) =>
      MessageView(icon: icon, title: title, message: message, actionLabel: actionLabel, onAction: onAction);
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final api = error is ApiException ? error as ApiException : null;
    final offline = api?.isConnectivity ?? false;
    return MessageView(
      icon: offline ? KzIcons.wifiOff : KzIcons.circleAlert,
      iconColor: offline ? KzColors.textMuted : KzColors.redLight,
      title: offline ? 'اتصال برقرار نیست' : 'بارگذاری انجام نشد',
      message: errorMessage(error),
      actionLabel: 'تلاش دوباره',
      onAction: onRetry,
    );
  }
}

class AsyncSliverBody<T> extends StatelessWidget {
  const AsyncSliverBody({super.key, required this.value, required this.onRetry, required this.data});

  final AsyncValue<T> value;
  final VoidCallback onRetry;
  final List<Widget> Function(T data) data;

  @override
  Widget build(BuildContext context) {
    return switch (value) {
      AsyncData(:final value) => SliverMainAxisGroup(slivers: data(value)),
      AsyncError(:final error) when !value.hasValue => SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: ErrorView(error: error, onRetry: onRetry),
        ),
      ),
      _ when value.hasValue => SliverMainAxisGroup(slivers: data(value.requireValue)),
      _ => const SliverFillRemaining(hasScrollBody: false, child: LoadingView()),
    };
  }
}

class KzRefresh extends StatelessWidget {
  const KzRefresh({super.key, required this.onRefresh, required this.child});

  final Future<void> Function() onRefresh;
  final Widget child;

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: onRefresh,
    color: KzColors.blueLight,
    backgroundColor: const Color(0xFF1A1A1C),
    child: child,
  );
}

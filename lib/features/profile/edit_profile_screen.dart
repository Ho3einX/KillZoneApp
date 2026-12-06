import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/session.dart';
import '../../core/format/persian.dart';
import '../../core/network/api_exception.dart';
import '../../data/models/user.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/buttons.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/fields.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/header.dart';
import '../../ui/widgets/media.dart';
import '../../ui/widgets/states.dart';
import '../auth/auth_flow.dart';
import 'profile_providers.dart';

final avatarKeysProvider = FutureProvider.autoDispose<List<String>>((ref) async {
  final cached = ref.read(sessionProvider).info?.avatars;
  if (cached != null && cached.isNotEmpty) return cached;
  return (await ref.watch(authRepositoryProvider).systemInfo()).avatars;
});

class EditProfileScreen extends ConsumerWidget {
  const EditProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    return KzScaffold(
      body: Column(
        children: [
          const KzHeader(title: 'ویرایش پروفایل'),
          Expanded(
            child: switch (me) {
              AsyncData(:final value) => _EditForm(user: value),
              AsyncError(:final error) => Center(
                child: ErrorView(error: error, onRetry: () => ref.invalidate(meProvider)),
              ),
              _ => const LoadingView(),
            },
          ),
        ],
      ),
    );
  }
}

class _EditForm extends ConsumerStatefulWidget {
  const _EditForm({required this.user});

  final Me user;

  @override
  ConsumerState<_EditForm> createState() => _EditFormState();
}

class _EditFormState extends ConsumerState<_EditForm> {
  late final TextEditingController _displayName = TextEditingController(text: widget.user.displayName);
  late final TextEditingController _username = TextEditingController(text: widget.user.codmUsername);
  late final TextEditingController _phone = TextEditingController(text: widget.user.phone);
  final _displayFocus = FocusNode();
  final _usernameFocus = FocusNode();
  final _phoneFocus = FocusNode();
  late String _avatar = widget.user.avatar;
  Map<String, String?> _errors = const {};
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_displayName, _username, _phone]) {
      c.dispose();
    }
    for (final f in [_displayFocus, _usernameFocus, _phoneFocus]) {
      f.dispose();
    }
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    final picked = await showKzSheet<String>(context, builder: (_) => _AvatarPicker(selected: _avatar));
    if (picked != null && mounted) setState(() => _avatar = picked);
  }

  Future<void> _save() async {
    if (_busy) return;
    final display = _displayName.text.trim();
    final username = _username.text.trim();
    final phone = Fa.latinDigits(_phone.text.trim());
    final errors = {
      'display_name': AuthValidators.name(display, 'نام نمایشی'),
      'codm_username': AuthValidators.name(username, 'نام کاربری بازی'),
      'phone': AuthValidators.phone(phone),
    };
    if (errors.values.any((e) => e != null)) {
      setState(() => _errors = errors);
      return;
    }
    final changedDisplay = display != widget.user.displayName ? display : null;
    final changedUsername = username != widget.user.codmUsername ? username : null;
    final changedPhone = phone != widget.user.phone ? phone : null;
    final avatarChanged = _avatar != widget.user.avatar;
    if (changedDisplay == null && changedUsername == null && changedPhone == null && !avatarChanged) {
      context.pop();
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _errors = const {};
    });
    final repo = ref.read(profileRepositoryProvider);
    try {
      String? message;
      if (changedDisplay != null || changedUsername != null || changedPhone != null) {
        message = (await repo.update(
          displayName: changedDisplay,
          codmUsername: changedUsername,
          phone: changedPhone,
        )).message;
      }
      if (avatarChanged) message = (await repo.setAvatar(_avatar)).message;
      ref.invalidate(meProvider);
      if (!mounted) return;
      context.showSuccess(message ?? 'ذخیره شد.');
      context.pop();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errors = {for (final k in e.fieldErrors.keys) k: e.fieldError(k)});
      if (e.fieldErrors.isEmpty) context.showError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Center(
          child: GestureDetector(
            onTap: _pickAvatar,
            child: Stack(
              children: [
                FramedAvatar(avatarKey: _avatar, size: 132),
                const PositionedDirectional(bottom: 10, start: 10, child: CircleAvatarBadge(icon: FLucideIcons.camera)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Center(child: Text('برای تغییر آواتار بزنید · از میان آواتارهای تأییدشده', style: KzText.caption)),
        const SizedBox(height: 22),
        KzTextField(
          controller: _displayName,
          focusNode: _displayFocus,
          label: 'نام نمایشی',
          errorText: _errors['display_name'],
          maxLength: 32,
          onSubmitted: (_) => _usernameFocus.requestFocus(),
        ),
        const SizedBox(height: 14),
        KzTextField(
          controller: _username,
          focusNode: _usernameFocus,
          label: 'نام کاربری بازی',
          errorText: _errors['codm_username'],
          maxLength: 32,
          onSubmitted: (_) => _phoneFocus.requestFocus(),
        ),
        const SizedBox(height: 14),
        KzTextField(
          controller: _phone,
          focusNode: _phoneFocus,
          label: 'شمارهٔ موبایل',
          errorText: _errors['phone'],
          keyboardType: TextInputType.phone,
          inputFormatters: const [PersianDigitsFormatter()],
          maxLength: 14,
          ltr: true,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _save(),
        ),
        const SizedBox(height: 10),
        GlassCard(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              const Icon(FLucideIcons.lock, size: 16, color: KzColors.textMuted),
              const SizedBox(width: 8),
              Expanded(child: Text('ایمیل ${widget.user.email} و UID بازی قابل تغییر نیستند.', style: KzText.caption)),
            ],
          ),
        ),
        const SizedBox(height: 24),
        KzButton(label: 'ذخیرهٔ تغییرات', loading: _busy, onPressed: _save),
      ],
    );
  }
}

class CircleAvatarBadge extends StatelessWidget {
  const CircleAvatarBadge({super.key, required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    width: 32,
    height: 32,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: KzColors.blueGradient,
      border: Border.all(color: KzColors.background, width: 2),
    ),
    child: Icon(icon, size: 16, color: Colors.white),
  );
}

class _AvatarPicker extends ConsumerWidget {
  const _AvatarPicker({required this.selected});

  final String selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final keys = ref.watch(avatarKeysProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('انتخاب آواتار', style: KzText.headline),
        const SizedBox(height: 12),
        switch (keys) {
          AsyncData(:final value) => GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            children: [
              for (final key in value)
                GestureDetector(
                  onTap: () => Navigator.of(context).pop(key),
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: key == selected ? KzColors.blueSky : Colors.transparent, width: 2),
                    ),
                    child: KzAvatar(avatarKey: key, size: 64, ring: false),
                  ),
                ),
            ],
          ),
          AsyncError(:final error) => ErrorView(error: error, onRetry: () => ref.invalidate(avatarKeysProvider)),
          _ => const LoadingView(),
        },
      ],
    );
  }
}

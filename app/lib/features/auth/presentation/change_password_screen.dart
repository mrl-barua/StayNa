import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../application/auth_controller.dart';
import '../data/auth_repository.dart';
import '../domain/auth_user.dart';

/// Self-service password change for the signed-in user (owner or tenant),
/// reached from the Profile screen. On success the server revokes every OTHER
/// session; the fresh token pair it returns is persisted by the repository so
/// this device stays signed in.
///
/// Doubles as the forced flow for admin-issued temporary passwords: when the
/// signed-in user carries `mustChangePassword`, the router redirects here
/// before the shell (nothing to pop beneath), the copy explains why, and a
/// successful change releases the redirect and lands on the role home.
class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  ConsumerState<ChangePasswordScreen> createState() =>
      _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _showCurrent = false;
  bool _showNew = false;
  bool _showConfirm = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _clearError(String _) {
    if (_error != null) setState(() => _error = null);
  }

  Future<void> _save() async {
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final user = await ref.read(authRepositoryProvider).changePassword(
            currentPassword: _current.text,
            newPassword: _new.text,
          );
      // The reply carries the user with `mustChangePassword` cleared — apply
      // it so the router's forced-change redirect releases immediately.
      ref.read(authControllerProvider.notifier).applyPasswordChanged(user);
      if (mounted) {
        Haptics.success();
        if (context.canPop()) {
          context.pop();
        } else {
          // Forced flow: this screen was reached via redirect, not a push —
          // there is nothing beneath, so enter the role shell explicitly.
          context.go(
            user.role == UserRole.owner ? '/o/dashboard' : '/t/home',
          );
        }
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Password changed')),
        );
      }
    } catch (e) {
      // Surfaces the server's 400 message ("Current password is incorrect").
      if (mounted) {
        Haptics.warning();
        setState(() {
          _saving = false;
          _error = apiErrorMessage(e);
        });
      }
    }
  }

  Widget _visibilityToggle(bool shown, VoidCallback onPressed) => IconButton(
        tooltip: shown ? 'Hide password' : 'Show password',
        icon: Icon(
          shown ? Icons.visibility_off_outlined : Icons.visibility_outlined,
        ),
        onPressed: onPressed,
      );

  @override
  Widget build(BuildContext context) {
    // Forced flow (admin-issued temporary password): the copy explains why
    // the user landed here instead of the shell.
    final forced = ref.watch(authControllerProvider
        .select((auth) => auth.valueOrNull?.mustChangePassword ?? false));
    return Scaffold(
      appBar: AppBar(title: const Text('Change password')),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + navBarInset(context)),
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  forced
                      ? 'Your account was issued a temporary password, so a '
                          'new password is required before you continue. '
                          'Enter the temporary password as your current one.'
                      : 'Changing your password signs you out of your other '
                          'devices.',
                  style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                        color: context.colors.textSecondary,
                      ),
                ),
                const SizedBox(height: 24),
                LabeledTextField(
                  label: 'Current password',
                  controller: _current,
                  obscureText: !_showCurrent,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.password],
                  onChanged: _clearError,
                  validator: (v) => v == null || v.isEmpty
                      ? 'Enter your current password'
                      : null,
                  suffixIcon: _visibilityToggle(
                    _showCurrent,
                    () => setState(() => _showCurrent = !_showCurrent),
                  ),
                ),
                const SizedBox(height: 16),
                LabeledTextField(
                  label: 'New password',
                  controller: _new,
                  helper: 'At least 8 characters',
                  obscureText: !_showNew,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.newPassword],
                  onChanged: _clearError,
                  validator: newPasswordValidator,
                  suffixIcon: _visibilityToggle(
                    _showNew,
                    () => setState(() => _showNew = !_showNew),
                  ),
                ),
                const SizedBox(height: 16),
                LabeledTextField(
                  label: 'Confirm new password',
                  controller: _confirm,
                  obscureText: !_showConfirm,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.newPassword],
                  onChanged: _clearError,
                  onFieldSubmitted: (_) => _save(),
                  validator: (v) =>
                      v != _new.text ? 'Passwords do not match' : null,
                  suffixIcon: _visibilityToggle(
                    _showConfirm,
                    () => setState(() => _showConfirm = !_showConfirm),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  ErrorBanner(message: _error!),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Change password'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

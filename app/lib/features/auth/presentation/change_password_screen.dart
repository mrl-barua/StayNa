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
import '../data/auth_repository.dart';

/// Self-service password change for the signed-in user (owner or tenant),
/// reached from the Profile screen. On success the server revokes every OTHER
/// session; the fresh token pair it returns is persisted by the repository so
/// this device stays signed in.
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
      await ref.read(authRepositoryProvider).changePassword(
            currentPassword: _current.text,
            newPassword: _new.text,
          );
      if (mounted) {
        Haptics.success();
        context.pop();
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
                  'Changing your password signs you out of your other devices.',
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

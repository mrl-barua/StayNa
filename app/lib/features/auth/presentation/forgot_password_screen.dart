import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../data/auth_repository.dart';

/// Self-service password reset, two steps on one screen:
///
/// 1. email → POST /auth/forgot-password emails a 6-digit code (the server
///    always answers 200, so the UI never reveals whether the email exists);
/// 2. code + new password → POST /auth/reset-password, then back to login
///    with a success snackbar. "Resend code" re-submits step 1 in place.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _codeSent = false;
  bool _showPassword = false;
  bool _showConfirm = false;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _clearError(String _) {
    if (_error != null) setState(() => _error = null);
  }

  Future<void> _sendCode({bool resend = false}) async {
    setState(() => _error = null);
    // On a resend the form shows the step-2 fields (likely still empty), so
    // skip validation — the email was already validated to get here.
    if (!resend && !_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      await ref
          .read(authRepositoryProvider)
          .forgotPassword(email: _email.text.trim());
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _codeSent = true;
      });
      if (resend) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('New code sent — check your email')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      Haptics.warning();
      setState(() {
        _submitting = false;
        _error = apiErrorMessage(e);
      });
    }
  }

  Future<void> _resetPassword() async {
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      await ref.read(authRepositoryProvider).resetPassword(
            email: _email.text.trim(),
            code: _code.text.trim(),
            newPassword: _password.text,
          );
      if (!mounted) return;
      Haptics.success();
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/login');
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Password reset — log in with your new password'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      Haptics.warning();
      setState(() {
        _submitting = false;
        _error = apiErrorMessage(e);
      });
    }
  }

  Widget _visibilityToggle(bool shown, VoidCallback onPressed) => IconButton(
        tooltip: shown ? 'Hide password' : 'Show password',
        icon: Icon(
          shown ? Icons.visibility_off_outlined : Icons.visibility_outlined,
        ),
        onPressed: onPressed,
      );

  Widget _submitButton(String label, VoidCallback onPressed) => FilledButton(
        onPressed: _submitting ? null : onPressed,
        child: _submitting
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Text(label),
      );

  List<Widget> _stepOne(BuildContext context) => [
        Text(
          "Enter your account email and we'll send you a 6-digit reset code.",
          style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                color: context.colors.textSecondary,
              ),
        ),
        const SizedBox(height: 24),
        LabeledTextField(
          label: 'Email',
          controller: _email,
          hint: 'you@example.com',
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.email],
          onChanged: _clearError,
          onFieldSubmitted: (_) => _sendCode(),
          validator: emailValidator,
        ),
        if (_error != null) ...[
          const SizedBox(height: 16),
          ErrorBanner(message: _error!),
        ],
        const SizedBox(height: 24),
        _submitButton('Send code', _sendCode),
      ];

  List<Widget> _stepTwo(BuildContext context) => [
        Text(
          'We sent a 6-digit code to ${_email.text.trim()}. '
          'It expires in 15 minutes.',
          style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                color: context.colors.textSecondary,
              ),
        ),
        const SizedBox(height: 24),
        LabeledTextField(
          label: 'Code',
          controller: _code,
          hint: '6-digit code',
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.oneTimeCode],
          onChanged: _clearError,
          validator: (v) =>
              v == null || !RegExp(r'^\d{6}$').hasMatch(v.trim())
                  ? 'Enter the 6-digit code from the email'
                  : null,
        ),
        const SizedBox(height: 16),
        LabeledTextField(
          label: 'New password',
          controller: _password,
          helper: 'At least 8 characters',
          obscureText: !_showPassword,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.newPassword],
          onChanged: _clearError,
          validator: newPasswordValidator,
          suffixIcon: _visibilityToggle(
            _showPassword,
            () => setState(() => _showPassword = !_showPassword),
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
          onFieldSubmitted: (_) => _resetPassword(),
          validator: (v) =>
              v != _password.text ? 'Passwords do not match' : null,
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
        _submitButton('Reset password', _resetPassword),
        const SizedBox(height: 8),
        TextButton(
          onPressed: _submitting ? null : () => _sendCode(resend: true),
          child: const Text('Resend code'),
        ),
      ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Forgot password')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Form(
                key: _formKey,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children:
                      _codeSent ? _stepTwo(context) : _stepOne(context),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

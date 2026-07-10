import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../../../l10n/l10n.dart';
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
          SnackBar(content: Text(context.l10n.authNewCodeSent)),
        );
      }
    } catch (e) {
      if (!mounted) return;
      Haptics.warning();
      setState(() {
        _submitting = false;
        _error = apiErrorMessage(e, context.l10n);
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
        SnackBar(
          content: Text(context.l10n.forgotResetSuccess),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      Haptics.warning();
      setState(() {
        _submitting = false;
        _error = apiErrorMessage(e, context.l10n);
      });
    }
  }

  Widget _visibilityToggle(bool shown, VoidCallback onPressed) => IconButton(
        tooltip: shown ? context.l10n.hidePassword : context.l10n.showPassword,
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
          context.l10n.forgotIntro,
          style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                color: context.colors.textSecondary,
              ),
        ),
        const SizedBox(height: 24),
        LabeledTextField(
          label: context.l10n.fieldEmailLabel,
          controller: _email,
          hint: context.l10n.fieldEmailHint,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.email],
          onChanged: _clearError,
          onFieldSubmitted: (_) => _sendCode(),
          validator: (v) => emailValidator(context.l10n, v),
        ),
        if (_error != null) ...[
          const SizedBox(height: 16),
          ErrorBanner(message: _error!),
        ],
        const SizedBox(height: 24),
        _submitButton(context.l10n.forgotSendCode, _sendCode),
      ];

  List<Widget> _stepTwo(BuildContext context) => [
        Text(
          context.l10n.authCodeSentTo(_email.text.trim()),
          style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                color: context.colors.textSecondary,
              ),
        ),
        const SizedBox(height: 24),
        LabeledTextField(
          label: context.l10n.authCodeLabel,
          controller: _code,
          hint: context.l10n.authCodeHint,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.oneTimeCode],
          onChanged: _clearError,
          validator: (v) =>
              v == null || !RegExp(r'^\d{6}$').hasMatch(v.trim())
                  ? context.l10n.authCodeValidator
                  : null,
        ),
        const SizedBox(height: 16),
        LabeledTextField(
          label: context.l10n.authNewPasswordLabel,
          controller: _password,
          helper: context.l10n.authPasswordHelper,
          obscureText: !_showPassword,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.newPassword],
          onChanged: _clearError,
          validator: (v) => newPasswordValidator(context.l10n, v),
          suffixIcon: _visibilityToggle(
            _showPassword,
            () => setState(() => _showPassword = !_showPassword),
          ),
        ),
        const SizedBox(height: 16),
        LabeledTextField(
          label: context.l10n.authConfirmNewPasswordLabel,
          controller: _confirm,
          obscureText: !_showConfirm,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.newPassword],
          onChanged: _clearError,
          onFieldSubmitted: (_) => _resetPassword(),
          validator: (v) => v != _password.text
              ? context.l10n.authPasswordsDoNotMatch
              : null,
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
        _submitButton(context.l10n.forgotResetButton, _resetPassword),
        const SizedBox(height: 8),
        TextButton(
          onPressed: _submitting ? null : () => _sendCode(resend: true),
          child: Text(context.l10n.authResendCode),
        ),
      ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.forgotPasswordTitle)),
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

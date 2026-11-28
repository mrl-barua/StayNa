import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/app_logo.dart';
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

  /// Logo, centred display title and the current step's one line of copy.
  List<Widget> _heading(BuildContext context, String line) {
    final text = Theme.of(context).textTheme;
    return [
      const Center(child: AppLogo(size: 64)),
      Gaps.h24,
      Text(
        context.l10n.forgotPasswordTitle,
        textAlign: TextAlign.center,
        style: text.displaySmall,
      ),
      Gaps.h8,
      Text(line, textAlign: TextAlign.center, style: text.bodyLarge),
      Gaps.h32,
    ];
  }

  Widget _link(String label, VoidCallback? onPressed) => TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: context.colors.textPrimary,
          textStyle: Theme.of(context).textTheme.labelMedium,
        ),
        child: Text(label),
      );

  List<Widget> _stepOne(BuildContext context) => [
        ..._heading(context, context.l10n.forgotIntro),
        LabeledTextField(
          label: context.l10n.fieldEmailLabel,
          controller: _email,
          hint: context.l10n.fieldEmailHint,
          icon: Icons.mail_outline,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.email],
          onChanged: _clearError,
          onFieldSubmitted: (_) => _sendCode(),
          validator: (v) => emailValidator(context.l10n, v),
        ),
        if (_error != null) ...[
          Gaps.h16,
          ErrorBanner(message: _error!),
        ],
        Gaps.h24,
        AppButton(
          label: context.l10n.forgotSendCode,
          large: true,
          busy: _submitting,
          onPressed: _sendCode,
        ),
      ];

  List<Widget> _stepTwo(BuildContext context) => [
        ..._heading(context, context.l10n.authCodeSentTo(_email.text.trim())),
        LabeledTextField(
          label: context.l10n.authCodeLabel,
          controller: _code,
          hint: context.l10n.authCodeHint,
          icon: Icons.pin_outlined,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.oneTimeCode],
          onChanged: _clearError,
          validator: (v) =>
              v == null || !RegExp(r'^\d{6}$').hasMatch(v.trim())
                  ? context.l10n.authCodeValidator
                  : null,
        ),
        Gaps.h16,
        PasswordField(
          label: context.l10n.authNewPasswordLabel,
          controller: _password,
          helper: context.l10n.authPasswordHelper,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.newPassword],
          onChanged: _clearError,
          validator: (v) => newPasswordValidator(context.l10n, v),
        ),
        Gaps.h16,
        PasswordField(
          label: context.l10n.authConfirmNewPasswordLabel,
          controller: _confirm,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.newPassword],
          onChanged: _clearError,
          onFieldSubmitted: (_) => _resetPassword(),
          validator: (v) => v != _password.text
              ? context.l10n.authPasswordsDoNotMatch
              : null,
        ),
        if (_error != null) ...[
          Gaps.h16,
          ErrorBanner(message: _error!),
        ],
        Gaps.h24,
        AppButton(
          label: context.l10n.forgotResetButton,
          large: true,
          busy: _submitting,
          onPressed: _resetPassword,
        ),
        Gaps.h8,
        _link(
          context.l10n.authResendCode,
          _submitting ? null : () => _sendCode(resend: true),
        ),
      ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Back circle only: returns to the login screen it was opened from.
      appBar: const AppTopBar(title: ''),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            Insets.lg,
            Insets.sm,
            Insets.lg,
            Insets.xl,
          ),
          child: Center(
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

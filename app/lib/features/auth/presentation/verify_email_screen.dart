import 'dart:async';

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
import '../application/auth_controller.dart';
import '../data/auth_repository.dart';
import '../domain/auth_user.dart';

/// Soft email verification, styled after the forgot-password screen. Two modes
/// on one screen:
///
/// 1. code entry — 6-digit code + Verify, with a cooldown-gated "Resend code";
/// 2. "Wrong email?" — new email + password → POST /auth/change-email, which
///    re-sends the code to the corrected address and returns to code entry.
///
/// Verification is never required: "Skip for now" (and the back button) leave
/// the account usable; the profile row keeps offering the nudge until the
/// email is verified.
class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({super.key});

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen> {
  static const _resendCooldown = Duration(seconds: 30);

  final _formKey = GlobalKey<FormState>();
  final _code = TextEditingController();
  final _newEmail = TextEditingController();
  final _password = TextEditingController();
  bool _changingEmail = false;
  bool _showPassword = false;
  bool _submitting = false;
  int _cooldownSeconds = 0;
  Timer? _cooldownTimer;
  String? _error;

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _code.dispose();
    _newEmail.dispose();
    _password.dispose();
    super.dispose();
  }

  String get _email =>
      ref.read(authControllerProvider).valueOrNull?.email ?? '';

  void _clearError(String _) {
    if (_error != null) setState(() => _error = null);
  }

  void _startCooldown() {
    _cooldownTimer?.cancel();
    setState(() => _cooldownSeconds = _resendCooldown.inSeconds);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return timer.cancel();
      setState(() => _cooldownSeconds--);
      if (_cooldownSeconds <= 0) timer.cancel();
    });
  }

  /// Leaves without verifying — verification is soft. Pops back when pushed
  /// from the profile row; from the post-registration flow (nothing to pop)
  /// lands on the role home.
  void _leave() {
    if (context.canPop()) {
      context.pop();
      return;
    }
    final user = ref.read(authControllerProvider).valueOrNull;
    context.go(user?.role == UserRole.owner ? '/o/dashboard' : '/t/home');
  }

  Future<void> _verify() async {
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      await ref
          .read(authRepositoryProvider)
          .verifyEmail(email: _email, code: _code.text.trim());
      // Flip emailVerified app-wide (profile row, future nudges) off the
      // authoritative /auth/me before leaving the screen.
      await ref.read(authControllerProvider.notifier).refreshUser();
      if (!mounted) return;
      Haptics.success();
      final message = context.l10n.verifySuccess;
      _leave();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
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

  Future<void> _resend() async {
    setState(() => _error = null);
    setState(() => _submitting = true);
    try {
      await ref.read(authRepositoryProvider).resendVerification(email: _email);
      if (!mounted) return;
      setState(() => _submitting = false);
      _startCooldown();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.authNewCodeSent)),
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

  Future<void> _changeEmail() async {
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      final user = await ref.read(authRepositoryProvider).changeEmail(
            newEmail: _newEmail.text.trim(),
            password: _password.text,
          );
      // The reply is the updated flat user summary — apply it so the header
      // (and this screen's "we sent a code to …" line) shows the new address.
      ref.read(authControllerProvider.notifier).applyUser(user);
      if (!mounted) return;
      Haptics.success();
      _password.clear();
      setState(() {
        _submitting = false;
        _changingEmail = false;
      });
      _startCooldown();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.verifyCodeSentTo(user.email))),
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

  List<Widget> _codeEntry(BuildContext context) => [
        Text(
          context.l10n.authCodeSentTo(_email),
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
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.oneTimeCode],
          onChanged: _clearError,
          onFieldSubmitted: (_) => _verify(),
          validator: (v) => v == null || !RegExp(r'^\d{6}$').hasMatch(v.trim())
              ? context.l10n.authCodeValidator
              : null,
        ),
        if (_error != null) ...[
          const SizedBox(height: 16),
          ErrorBanner(message: _error!),
        ],
        const SizedBox(height: 24),
        _submitButton(context.l10n.verifyButton, _verify),
        const SizedBox(height: 8),
        TextButton(
          onPressed: _submitting || _cooldownSeconds > 0 ? null : _resend,
          child: Text(
            _cooldownSeconds > 0
                ? context.l10n.verifyResendCooldown(_cooldownSeconds)
                : context.l10n.authResendCode,
          ),
        ),
        TextButton(
          onPressed: _submitting
              ? null
              : () => setState(() {
                    _error = null;
                    _changingEmail = true;
                  }),
          child: Text(context.l10n.verifyWrongEmail),
        ),
        TextButton(
          onPressed: _submitting ? null : _leave,
          child: Text(context.l10n.verifySkipForNow),
        ),
      ];

  List<Widget> _changeEmailForm(BuildContext context) => [
        Text(
          context.l10n.verifyChangeEmailIntro,
          style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                color: context.colors.textSecondary,
              ),
        ),
        const SizedBox(height: 24),
        LabeledTextField(
          label: context.l10n.verifyNewEmailLabel,
          controller: _newEmail,
          hint: context.l10n.fieldEmailHint,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.email],
          onChanged: _clearError,
          validator: (v) => emailValidator(context.l10n, v),
        ),
        const SizedBox(height: 16),
        LabeledTextField(
          label: context.l10n.fieldPasswordLabel,
          controller: _password,
          helper: context.l10n.verifyPasswordHelper,
          obscureText: !_showPassword,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.password],
          onChanged: _clearError,
          onFieldSubmitted: (_) => _changeEmail(),
          validator: (v) => v == null || v.isEmpty
              ? context.l10n.validatorPasswordRequired
              : null,
          suffixIcon: IconButton(
            tooltip: _showPassword
                ? context.l10n.hidePassword
                : context.l10n.showPassword,
            icon: Icon(
              _showPassword
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
            ),
            onPressed: () => setState(() => _showPassword = !_showPassword),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 16),
          ErrorBanner(message: _error!),
        ],
        const SizedBox(height: 24),
        _submitButton(context.l10n.verifyUpdateEmailButton, _changeEmail),
        const SizedBox(height: 8),
        TextButton(
          onPressed: _submitting
              ? null
              : () => setState(() {
                    _error = null;
                    _changingEmail = false;
                  }),
          child: Text(context.l10n.verifyBackToCodeEntry),
        ),
      ];

  @override
  Widget build(BuildContext context) {
    // Keep the "sent to …" line live when change-email updates the user.
    ref.watch(authControllerProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.verifyEmailTitle),
        leading: BackButton(onPressed: _leave),
      ),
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
                  children: _changingEmail
                      ? _changeEmailForm(context)
                      : _codeEntry(context),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'dart:async';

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

  /// Logo, centred display title and the current step's one line of copy.
  List<Widget> _heading(BuildContext context, String line) {
    final text = Theme.of(context).textTheme;
    return [
      const Center(child: AppLogo(size: 64)),
      Gaps.h24,
      Text(
        context.l10n.verifyEmailTitle,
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

  List<Widget> _codeEntry(BuildContext context) => [
        ..._heading(context, context.l10n.authCodeSentTo(_email)),
        LabeledTextField(
          label: context.l10n.authCodeLabel,
          controller: _code,
          hint: context.l10n.authCodeHint,
          icon: Icons.pin_outlined,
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
          Gaps.h16,
          ErrorBanner(message: _error!),
        ],
        Gaps.h24,
        AppButton(
          label: context.l10n.verifyButton,
          large: true,
          busy: _submitting,
          onPressed: _verify,
        ),
        Gaps.h8,
        _link(
          _cooldownSeconds > 0
              ? context.l10n.verifyResendCooldown(_cooldownSeconds)
              : context.l10n.authResendCode,
          _submitting || _cooldownSeconds > 0 ? null : _resend,
        ),
        _link(
          context.l10n.verifyWrongEmail,
          _submitting
              ? null
              : () => setState(() {
                    _error = null;
                    _changingEmail = true;
                  }),
        ),
        _link(context.l10n.verifySkipForNow, _submitting ? null : _leave),
      ];

  List<Widget> _changeEmailForm(BuildContext context) => [
        ..._heading(context, context.l10n.verifyChangeEmailIntro),
        LabeledTextField(
          label: context.l10n.verifyNewEmailLabel,
          controller: _newEmail,
          hint: context.l10n.fieldEmailHint,
          icon: Icons.mail_outline,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.email],
          onChanged: _clearError,
          validator: (v) => emailValidator(context.l10n, v),
        ),
        Gaps.h16,
        PasswordField(
          label: context.l10n.fieldPasswordLabel,
          controller: _password,
          helper: context.l10n.verifyPasswordHelper,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.password],
          onChanged: _clearError,
          onFieldSubmitted: (_) => _changeEmail(),
          validator: (v) => v == null || v.isEmpty
              ? context.l10n.validatorPasswordRequired
              : null,
        ),
        if (_error != null) ...[
          Gaps.h16,
          ErrorBanner(message: _error!),
        ],
        Gaps.h24,
        AppButton(
          label: context.l10n.verifyUpdateEmailButton,
          large: true,
          busy: _submitting,
          onPressed: _changeEmail,
        ),
        Gaps.h8,
        _link(
          context.l10n.verifyBackToCodeEntry,
          _submitting
              ? null
              : () => setState(() {
                    _error = null;
                    _changingEmail = false;
                  }),
        ),
      ];

  @override
  Widget build(BuildContext context) {
    // Keep the "sent to …" line live when change-email updates the user.
    ref.watch(authControllerProvider);
    return Scaffold(
      // Back circle only. It pops when pushed from the profile row; after
      // registration (nothing to pop) it goes to /splash, which the router
      // redirects to the role home, the same place as "Skip for now".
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

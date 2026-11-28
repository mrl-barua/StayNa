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

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _clearError(String _) {
    if (_error != null) setState(() => _error = null);
  }

  Future<void> _submit() async {
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;
    await ref.read(authControllerProvider.notifier).login(
          email: _email.text.trim(),
          password: _password.text,
        );
    final state = ref.read(authControllerProvider);
    if (state.hasError && mounted) {
      Haptics.warning();
      setState(() => _error = apiErrorMessage(state.error!, context.l10n));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final isLoading = ref.watch(authControllerProvider).isLoading;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return Scaffold(
      // Back circle only: returns to the welcome screen it was opened from.
      appBar: const AppTopBar(title: '', backFallback: '/welcome'),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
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
                    child: _Entrance(
                      child: Form(
                        key: _formKey,
                        autovalidateMode: AutovalidateMode.onUserInteraction,
                        child: AutofillGroup(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Center(child: AppLogo(size: 64)),
                              Gaps.h24,
                              Text(
                                l10n.loginTitle,
                                textAlign: TextAlign.center,
                                style: text.displaySmall,
                              ),
                              Gaps.h8,
                              Text(
                                l10n.loginSubtitle,
                                textAlign: TextAlign.center,
                                style: text.bodyLarge,
                              ),
                              Gaps.h32,
                              LabeledTextField(
                                label: l10n.fieldEmailLabel,
                                controller: _email,
                                hint: l10n.fieldEmailHint,
                                icon: Icons.mail_outline,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                autofillHints: const [AutofillHints.email],
                                onChanged: _clearError,
                                validator: (v) => emailValidator(l10n, v),
                              ),
                              Gaps.h16,
                              PasswordField(
                                label: l10n.fieldPasswordLabel,
                                controller: _password,
                                hint: l10n.loginPasswordHint,
                                textInputAction: TextInputAction.done,
                                autofillHints: const [AutofillHints.password],
                                onChanged: _clearError,
                                onFieldSubmitted: (_) => _submit(),
                                validator: (v) => v == null || v.isEmpty
                                    ? l10n.loginEnterYourPassword
                                    : null,
                              ),
                              Gaps.h4,
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: isLoading
                                      ? null
                                      : () =>
                                          context.push('/forgot-password'),
                                  style: TextButton.styleFrom(
                                    foregroundColor:
                                        context.colors.textPrimary,
                                    textStyle: text.labelMedium,
                                  ),
                                  child: Text(l10n.loginForgotPassword),
                                ),
                              ),
                              if (_error != null) ...[
                                Gaps.h8,
                                ErrorBanner(message: _error!),
                              ],
                              Gaps.h16,
                              AppButton(
                                label: l10n.loginButton,
                                large: true,
                                busy: isLoading,
                                onPressed: _submit,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (!keyboardOpen) _RegisterBar(enabled: !isLoading),
          ],
        ),
      ),
    );
  }
}

/// Footer line: "Have an invite code? Register".
class _RegisterBar extends StatelessWidget {
  const _RegisterBar({required this.enabled});

  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final body = Theme.of(context).textTheme.bodyMedium!;
    return SizedBox(
      width: double.infinity,
      child: TextButton(
        onPressed: enabled ? () => context.push('/register') : null,
        style: TextButton.styleFrom(
          minimumSize: const Size.fromHeight(Sizes.action),
          shape: const RoundedRectangleBorder(),
        ),
        child: Text.rich(
          TextSpan(
            text: context.l10n.loginHaveInviteCode,
            style: body.copyWith(color: colors.textPrimary),
            children: [
              TextSpan(
                text: context.l10n.loginRegisterLink,
                style: body.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w600,
                  decoration: TextDecoration.underline,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One-shot fade + 12dp upward slide on first build (250ms ease-out,
/// transform/opacity only); instant under reduced motion.
class _Entrance extends StatelessWidget {
  const _Entrance({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 250),
      curve: Curves.easeOut,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 12 * (1 - t)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

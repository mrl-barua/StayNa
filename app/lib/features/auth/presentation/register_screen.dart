import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../../../l10n/l10n.dart';
import '../application/auth_controller.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _inviteCode = TextEditingController();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _inviteCode.dispose();
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  void _clearError(String _) {
    if (_error != null) setState(() => _error = null);
  }

  Future<void> _submit() async {
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;
    await ref.read(authControllerProvider.notifier).register(
          inviteCode: _inviteCode.text.trim().toUpperCase(),
          email: _email.text.trim(),
          password: _password.text,
          name: _name.text.trim(),
          phone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
        );
    if (!mounted) return;
    final state = ref.read(authControllerProvider);
    if (state.hasError) {
      Haptics.warning();
      setState(() => _error = apiErrorMessage(state.error!, context.l10n));
      return;
    }
    // Soft verification nudge: a fresh account is unverified, so route the
    // happy path through the verify-email screen ("Skip for now" is always
    // available there). go() via the router provider — the auth-state change
    // also triggers the router's own redirect off /register, and whichever
    // runs first, /verify-email is a stay-put location for signed-in users.
    final user = state.valueOrNull;
    if (user != null && !user.emailVerified) {
      ref.read(routerProvider).go('/verify-email');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final isLoading = ref.watch(authControllerProvider).isLoading;

    return Scaffold(
      // Back circle only: returns to the screen it was opened from.
      appBar: const AppTopBar(title: '', backFallback: '/welcome'),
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
                  children: [
                    Text(
                      l10n.registerTitle,
                      textAlign: TextAlign.center,
                      style: text.displaySmall,
                    ),
                    Gaps.h8,
                    Text(
                      l10n.registerInviteCodeHelper,
                      textAlign: TextAlign.center,
                      style: text.bodyLarge,
                    ),
                    Gaps.h32,
                    LabeledTextField(
                      label: l10n.registerInviteCodeLabel,
                      controller: _inviteCode,
                      hint: l10n.registerInviteCodeHint,
                      icon: Icons.key_outlined,
                      textCapitalization: TextCapitalization.characters,
                      textInputAction: TextInputAction.next,
                      onChanged: _clearError,
                      validator: (v) => v == null || v.trim().isEmpty
                          ? l10n.registerInviteCodeRequired
                          : null,
                    ),
                    Gaps.h16,
                    LabeledTextField(
                      label: l10n.registerFullNameLabel,
                      controller: _name,
                      icon: Icons.person_outline,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.name],
                      onChanged: _clearError,
                      validator: (v) => v == null || v.trim().isEmpty
                          ? l10n.validatorNameRequired
                          : null,
                    ),
                    Gaps.h16,
                    LabeledTextField(
                      label: l10n.fieldEmailLabel,
                      controller: _email,
                      icon: Icons.mail_outline,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.email],
                      onChanged: _clearError,
                      validator: (v) => emailValidator(l10n, v),
                    ),
                    Gaps.h16,
                    LabeledTextField(
                      label: l10n.fieldPhoneOptionalLabel,
                      controller: _phone,
                      icon: Icons.smartphone,
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.telephoneNumber],
                      onChanged: _clearError,
                    ),
                    Gaps.h16,
                    PasswordField(
                      label: l10n.fieldPasswordLabel,
                      controller: _password,
                      helper: l10n.authPasswordHelper,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.newPassword],
                      onChanged: _clearError,
                      onFieldSubmitted: (_) => _submit(),
                      validator: (v) => newPasswordValidator(l10n, v),
                    ),
                    if (_error != null) ...[
                      Gaps.h16,
                      ErrorBanner(message: _error!),
                    ],
                    Gaps.h24,
                    AppButton(
                      label: l10n.registerTitle,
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
    );
  }
}

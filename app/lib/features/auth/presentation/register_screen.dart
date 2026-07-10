import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/router/app_router.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/utils/validators.dart';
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
  bool _showPassword = false;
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
    final isLoading = ref.watch(authControllerProvider).isLoading;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.registerTitle),
        leading: BackButton(onPressed: () => context.go('/login')),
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
                  children: [
                    LabeledTextField(
                      label: l10n.registerInviteCodeLabel,
                      controller: _inviteCode,
                      hint: l10n.registerInviteCodeHint,
                      helper: l10n.registerInviteCodeHelper,
                      textCapitalization: TextCapitalization.characters,
                      textInputAction: TextInputAction.next,
                      onChanged: _clearError,
                      validator: (v) => v == null || v.trim().isEmpty
                          ? l10n.registerInviteCodeRequired
                          : null,
                    ),
                    const SizedBox(height: 16),
                    LabeledTextField(
                      label: l10n.registerFullNameLabel,
                      controller: _name,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.name],
                      onChanged: _clearError,
                      validator: (v) => v == null || v.trim().isEmpty
                          ? l10n.validatorNameRequired
                          : null,
                    ),
                    const SizedBox(height: 16),
                    LabeledTextField(
                      label: l10n.fieldEmailLabel,
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.email],
                      onChanged: _clearError,
                      validator: (v) => emailValidator(l10n, v),
                    ),
                    const SizedBox(height: 16),
                    LabeledTextField(
                      label: l10n.fieldPhoneOptionalLabel,
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.telephoneNumber],
                      onChanged: _clearError,
                    ),
                    const SizedBox(height: 16),
                    LabeledTextField(
                      label: l10n.fieldPasswordLabel,
                      controller: _password,
                      helper: l10n.authPasswordHelper,
                      obscureText: !_showPassword,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.newPassword],
                      onChanged: _clearError,
                      onFieldSubmitted: (_) => _submit(),
                      validator: (v) => newPasswordValidator(l10n, v),
                      suffixIcon: IconButton(
                        tooltip:
                            _showPassword ? l10n.hidePassword : l10n.showPassword,
                        icon: Icon(
                          _showPassword
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                        ),
                        onPressed: () =>
                            setState(() => _showPassword = !_showPassword),
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 16),
                      ErrorBanner(message: _error!),
                    ],
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: isLoading ? null : _submit,
                      child: isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(l10n.registerTitle),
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

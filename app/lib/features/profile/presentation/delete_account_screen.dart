import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../../../l10n/l10n.dart';
import '../../auth/application/auth_controller.dart';

/// Self-service account deletion (a Google Play requirement): explains the
/// consequences, then requires the password AND typing DELETE before the
/// danger-styled submit enables the DELETE /auth/account call.
///
/// On the 204 the local session is purged exactly like logout (the auth
/// controller drops state, the router lands on /login) with a farewell
/// snackbar. Backend 409s (tenant with an active tenancy, owner with
/// non-archived tenancies) surface verbatim in the ErrorBanner — they explain
/// the move-out preconditions.
class DeleteAccountScreen extends ConsumerStatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  ConsumerState<DeleteAccountScreen> createState() =>
      _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends ConsumerState<DeleteAccountScreen> {
  static const _confirmWord = 'DELETE';

  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _showPassword = false;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _clearError(String _) {
    if (_error != null) setState(() => _error = null);
  }

  Future<void> _submit() async {
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    // Captured before the await: on success the auth state flips to signed-out
    // and the router replaces this screen with /login, but the app-level
    // ScaffoldMessenger outlives the navigation so the snackbar still shows.
    final messenger = ScaffoldMessenger.of(context);
    final farewell = context.l10n.deleteAccountDone;
    try {
      await ref
          .read(authControllerProvider.notifier)
          .deleteAccount(password: _password.text);
      messenger.showSnackBar(
        SnackBar(content: Text(farewell)),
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

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;
    final l10n = context.l10n;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.deleteAccountTitle)),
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
                    Icon(Icons.warning_amber_rounded,
                        size: 40, color: colors.danger),
                    const SizedBox(height: 12),
                    Text(
                      l10n.deleteAccountHeadline,
                      textAlign: TextAlign.center,
                      style: textTheme.titleMedium,
                    ),
                    const SizedBox(height: 16),
                    _Consequence(
                      icon: Icons.block_outlined,
                      text: l10n.deleteAccountConsequenceSignIn,
                    ),
                    _Consequence(
                      icon: Icons.person_off_outlined,
                      text: l10n.deleteAccountConsequencePersonal,
                    ),
                    _Consequence(
                      icon: Icons.receipt_long_outlined,
                      text: l10n.deleteAccountConsequenceRecords,
                    ),
                    const SizedBox(height: 24),
                    LabeledTextField(
                      label: l10n.fieldPasswordLabel,
                      controller: _password,
                      helper: l10n.deleteAccountPasswordHelper,
                      obscureText: !_showPassword,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.password],
                      onChanged: _clearError,
                      validator: (v) => v == null || v.isEmpty
                          ? l10n.validatorPasswordRequired
                          : null,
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
                    const SizedBox(height: 16),
                    LabeledTextField(
                      label: l10n.deleteAccountTypeToConfirm(_confirmWord),
                      controller: _confirm,
                      hint: _confirmWord,
                      textCapitalization: TextCapitalization.characters,
                      textInputAction: TextInputAction.done,
                      onChanged: _clearError,
                      onFieldSubmitted: (_) => _submit(),
                      validator: (v) => v?.trim() != _confirmWord
                          ? l10n.deleteAccountTypeToConfirmError(_confirmWord)
                          : null,
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 16),
                      ErrorBanner(message: _error!),
                    ],
                    const SizedBox(height: 24),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: colors.danger,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: _submitting ? null : _submit,
                      child: _submitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(l10n.deleteAccountSubmit),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _submitting
                          ? null
                          : () => Navigator.of(context).maybePop(),
                      child: Text(l10n.commonCancel),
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

class _Consequence extends StatelessWidget {
  const _Consequence({required this.icon, required this.text});


  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: colors.textSecondary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium!
                  .copyWith(color: colors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

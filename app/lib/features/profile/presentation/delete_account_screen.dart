import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../../../core/widgets/pill_nav_bar.dart';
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
    final text = Theme.of(context).textTheme;
    final l10n = context.l10n;
    final consequence = text.bodyLarge!.copyWith(color: colors.danger);

    return Scaffold(
      appBar: AppTopBar(title: l10n.deleteAccountTitle, close: true),
      bottomNavigationBar: BottomActions(
        children: [
          // Stacked: the two labels do not fit side by side.
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppButton(
                kind: AppButtonKind.dangerConfirm,
                label: l10n.deleteAccountSubmit,
                large: true,
                busy: _submitting,
                onPressed: _submit,
              ),
              Gaps.h12,
              AppButton(
                kind: AppButtonKind.plain,
                label: l10n.commonCancel,
                large: true,
                onPressed: _submitting
                    ? null
                    : () => Navigator.of(context).maybePop(),
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            Insets.lg,
            Insets.sm,
            Insets.lg,
            navBarInset(context),
          ),
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppCard(
                  color: colors.overdueBg,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.deleteAccountHeadline,
                        style: text.titleLarge!.copyWith(color: colors.danger),
                      ),
                      Gaps.h12,
                      Text(
                        l10n.deleteAccountConsequenceSignIn,
                        style: consequence,
                      ),
                      Gaps.h8,
                      Text(
                        l10n.deleteAccountConsequencePersonal,
                        style: consequence,
                      ),
                      Gaps.h8,
                      Text(
                        l10n.deleteAccountConsequenceRecords,
                        style: consequence,
                      ),
                    ],
                  ),
                ),
                Gaps.h24,
                PasswordField(
                  label: l10n.fieldPasswordLabel,
                  controller: _password,
                  helper: l10n.deleteAccountPasswordHelper,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.password],
                  onChanged: _clearError,
                  validator: (v) => v == null || v.isEmpty
                      ? l10n.validatorPasswordRequired
                      : null,
                ),
                Gaps.h16,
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
                  Gaps.h16,
                  ErrorBanner(message: _error!),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

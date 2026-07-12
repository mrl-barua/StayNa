import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../l10n/l10n.dart';
import '../application/rooms_providers.dart';
import '../data/rooms_repository.dart';
import '../domain/models.dart';

/// Owner-only editor for a tenant's private, owner-managed fields
/// (permanent address + ID), collected on paper. PATCH /profiles/tenants/:id.
///
/// [detail] is the fast path (pushed from the tenant detail screen); when
/// null — a cold deep-link tap — the detail is fetched by [tenancyId] so the
/// screen still resolves.
class TenantIdentityScreen extends ConsumerWidget {
  const TenantIdentityScreen({
    super.key,
    required this.tenancyId,
    this.detail,
  });

  final String tenancyId;
  final TenancyDetail? detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final passed = detail;
    if (passed != null) return _IdentityForm(detail: passed);

    final l10n = context.l10n;
    final async = ref.watch(tenancyDetailProvider(tenancyId));
    return async.when(
      loading: () => Scaffold(
        appBar: AppBar(title: Text(l10n.tenancyAddressIdTitle)),
        body: const SkeletonList(rows: 3),
      ),
      error: (error, _) => Scaffold(
        appBar: AppBar(title: Text(l10n.tenancyAddressIdTitle)),
        body: ErrorRetryView(
          error: error,
          onRetry: () => ref.invalidate(tenancyDetailProvider(tenancyId)),
        ),
      ),
      data: (resolved) => _IdentityForm(detail: resolved),
    );
  }
}

class _IdentityForm extends ConsumerStatefulWidget {
  const _IdentityForm({required this.detail});

  final TenancyDetail detail;

  @override
  ConsumerState<_IdentityForm> createState() => _IdentityFormState();
}

class _IdentityFormState extends ConsumerState<_IdentityForm> {
  final _formKey = GlobalKey<FormState>();
  late final _address =
      TextEditingController(text: widget.detail.permanentAddress);
  late final _idType = TextEditingController(text: widget.detail.idType);
  late final _idNumber = TextEditingController(text: widget.detail.idNumber);
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _address.dispose();
    _idType.dispose();
    _idNumber.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(roomsRepositoryProvider).updateTenantProfile(
            widget.detail.tenancy.id,
            permanentAddress: _address.text.trim(),
            idType: _idType.text.trim(),
            idNumber: _idNumber.text.trim(),
          );
      ref.invalidate(tenancyDetailProvider(widget.detail.tenancy.id));
      if (mounted) {
        Haptics.success();
        final l10n = context.l10n;
        context.pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.tenancyDetailsUpdatedSnack)),
        );
      }
    } catch (e) {
      if (mounted) {
        Haptics.warning();
        setState(() {
          _saving = false;
          _error = apiErrorMessage(e, context.l10n);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.tenancyAddressIdTitle)),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + navBarInset(context)),
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.tenancyIdentityIntro,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium!
                      .copyWith(color: colors.textSecondary),
                ),
                const SizedBox(height: 24),
                LabeledTextField(
                  label: l10n.tenancyPermanentAddressLabel,
                  controller: _address,
                  hint: l10n.tenancyAddressHint,
                  maxLines: 2,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 16),
                LabeledTextField(
                  label: l10n.tenancyIdTypeLabel,
                  controller: _idType,
                  hint: l10n.tenancyIdTypeHint,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 16),
                LabeledTextField(
                  label: l10n.tenancyIdNumberLabel,
                  controller: _idNumber,
                  hint: l10n.tenancyIdNumberHint,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _save(),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  ErrorBanner(message: _error!),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : Text(l10n.profileSaveChanges),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

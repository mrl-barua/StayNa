import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../application/rooms_providers.dart';
import '../data/rooms_repository.dart';
import '../domain/models.dart';

/// Owner-only editor for a tenant's private, owner-managed fields
/// (permanent address + ID), collected on paper. PATCH /profiles/tenants/:id.
class TenantIdentityScreen extends ConsumerStatefulWidget {
  const TenantIdentityScreen({super.key, required this.detail});

  final TenancyDetail detail;

  @override
  ConsumerState<TenantIdentityScreen> createState() =>
      _TenantIdentityScreenState();
}

class _TenantIdentityScreenState extends ConsumerState<TenantIdentityScreen> {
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
        context.pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tenant details updated')),
        );
      }
    } catch (e) {
      if (mounted) {
        Haptics.warning();
        setState(() {
          _saving = false;
          _error = apiErrorMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Scaffold(
      appBar: AppBar(title: const Text('Address & ID')),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + navBarInset(context)),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'These details are private — visible only to you. Use them '
                  'for your own records (e.g. collected on paper at move-in).',
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium!
                      .copyWith(color: colors.textSecondary),
                ),
                const SizedBox(height: 24),
                LabeledTextField(
                  label: 'Permanent address',
                  controller: _address,
                  hint: 'e.g. 123 Mabini St, Quezon City',
                  maxLines: 2,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 16),
                LabeledTextField(
                  label: 'ID type',
                  controller: _idType,
                  hint: "e.g. Driver's License",
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 16),
                LabeledTextField(
                  label: 'ID number',
                  controller: _idNumber,
                  hint: 'e.g. N01-23-456789',
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _save(),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    _error!,
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium!
                        .copyWith(color: colors.danger),
                  ),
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
                      : const Text('Save changes'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../../../l10n/l10n.dart';
import '../application/rooms_providers.dart';
import '../data/rooms_repository.dart';
import '../domain/models.dart';

/// Create or edit a boarding house (full-screen creation modal pattern).
class HouseFormScreen extends ConsumerStatefulWidget {
  const HouseFormScreen({super.key, this.existing});

  final House? existing;

  @override
  ConsumerState<HouseFormScreen> createState() => _HouseFormScreenState();
}

class _HouseFormScreenState extends ConsumerState<HouseFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _address = TextEditingController(text: widget.existing?.address);
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final repository = ref.read(roomsRepositoryProvider);
      if (widget.existing == null) {
        await repository.createHouse(
          name: _name.text.trim(),
          address: _address.text.trim(),
        );
      } else {
        await repository.updateHouse(
          widget.existing!.id,
          name: _name.text.trim(),
          address: _address.text.trim(),
        );
      }
      ref.invalidate(roomsOverviewProvider);
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = apiErrorMessage(e, context.l10n);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(isEdit ? l10n.houseFormEditTitle : l10n.houseFormNewTitle),
      ),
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
                LabeledTextField(
                  label: l10n.fieldNameLabel,
                  controller: _name,
                  hint: l10n.houseNameHint,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  validator: (v) => v == null || v.trim().isEmpty
                      ? l10n.validatorNameRequired
                      : null,
                ),
                const SizedBox(height: 16),
                LabeledTextField(
                  label: l10n.houseAddressLabel,
                  controller: _address,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? l10n.houseAddressRequired
                      : null,
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  ErrorBanner(message: _error!),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _saving ? null : _submit,
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : Text(
                          isEdit
                              ? l10n.profileSaveChanges
                              : l10n.houseFormCreateButton,
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

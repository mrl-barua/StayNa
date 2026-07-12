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

/// Create a room in a house, or edit an existing one.
class RoomFormScreen extends ConsumerStatefulWidget {
  const RoomFormScreen({super.key, this.houseId, this.existing})
      : assert(houseId != null || existing != null);

  final String? houseId;
  final RoomSummary? existing;

  @override
  ConsumerState<RoomFormScreen> createState() => _RoomFormScreenState();
}

class _RoomFormScreenState extends ConsumerState<RoomFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _capacity = TextEditingController(
      text: widget.existing?.capacity.toString() ?? '1');
  late final _rate = TextEditingController(
      text: widget.existing == null
          ? null
          : _trimZeros(widget.existing!.monthlyRate));
  late final _notes = TextEditingController(text: widget.existing?.notes);
  bool _saving = false;
  String? _error;

  static String _trimZeros(double value) =>
      value == value.roundToDouble() ? value.toInt().toString() : '$value';

  @override
  void dispose() {
    _name.dispose();
    _capacity.dispose();
    _rate.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final repository = ref.read(roomsRepositoryProvider);
      final name = _name.text.trim();
      final capacity = int.parse(_capacity.text.trim());
      final rate = double.parse(_rate.text.trim());
      final notes = _notes.text.trim();
      if (widget.existing == null) {
        await repository.createRoom(
          widget.houseId!,
          name: name,
          capacity: capacity,
          monthlyRate: rate,
          notes: notes,
        );
      } else {
        await repository.updateRoom(
          widget.existing!.id,
          name: name,
          capacity: capacity,
          monthlyRate: rate,
          notes: notes,
        );
        ref.invalidate(roomDetailProvider(widget.existing!.id));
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
        title: Text(isEdit ? l10n.roomsFormEditTitle : l10n.roomsFormNewTitle),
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
                  label: l10n.roomsNameLabel,
                  controller: _name,
                  hint: l10n.roomsNameHint,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  validator: (v) => v == null || v.trim().isEmpty
                      ? l10n.validatorNameRequired
                      : null,
                ),
                const SizedBox(height: 16),
                LabeledTextField(
                  label: l10n.roomsCapacityLabel,
                  controller: _capacity,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.next,
                  helper: l10n.roomsCapacityHelper,
                  validator: (v) {
                    final n = int.tryParse(v?.trim() ?? '');
                    if (n == null || n < 1 || n > 20) {
                      return l10n.roomsCapacityValidator;
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                LabeledTextField(
                  label: l10n.roomsMonthlyRateLabel,
                  controller: _rate,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  textInputAction: TextInputAction.next,
                  helper: l10n.roomsMonthlyRateHelper,
                  validator: (v) {
                    final n = double.tryParse(v?.trim() ?? '');
                    if (n == null || n <= 0) {
                      return l10n.roomsInvalidAmountValidator;
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                LabeledTextField(
                  label: l10n.roomsNotesLabel,
                  controller: _notes,
                  hint: l10n.roomsNotesHint,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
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
                              : l10n.roomsCreateRoomButton,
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

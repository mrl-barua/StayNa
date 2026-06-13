import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../../../core/widgets/pill_nav_bar.dart';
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
          _error = apiErrorMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return Scaffold(
      appBar: AppBar(title: Text(isEdit ? 'Edit room' : 'New room')),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + navBarInset(context)),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LabeledTextField(
                  label: 'Room name',
                  controller: _name,
                  hint: 'e.g. Room 2A',
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Name is required' : null,
                ),
                const SizedBox(height: 16),
                LabeledTextField(
                  label: 'Capacity (beds)',
                  controller: _capacity,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.next,
                  helper: 'How many tenants can share this room',
                  validator: (v) {
                    final n = int.tryParse(v?.trim() ?? '');
                    if (n == null || n < 1 || n > 20) {
                      return 'Enter a number from 1 to 20';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                LabeledTextField(
                  label: 'Monthly rate (₱)',
                  controller: _rate,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  textInputAction: TextInputAction.next,
                  helper: 'Default rent for new tenants in this room',
                  validator: (v) {
                    final n = double.tryParse(v?.trim() ?? '');
                    if (n == null || n <= 0) return 'Enter a valid amount';
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                LabeledTextField(
                  label: 'Notes (optional)',
                  controller: _notes,
                  hint: 'e.g. Window facing street',
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    _error!,
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium!
                        .copyWith(color: context.colors.danger),
                  ),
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
                      : Text(isEdit ? 'Save changes' : 'Create room'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/utils/formats.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../application/visitor_passes_providers.dart';
import '../data/visitor_passes_repository.dart';

/// Matches the backend DTO cap on `durationDays`.
const _maxDurationDays = 30;

/// Full-screen request flow: visitor name, visit date (today or later),
/// duration in days, optional note. The owner is notified on submit.
class NewVisitorPassScreen extends ConsumerStatefulWidget {
  const NewVisitorPassScreen({super.key});

  @override
  ConsumerState<NewVisitorPassScreen> createState() =>
      _NewVisitorPassScreenState();
}

class _NewVisitorPassScreenState extends ConsumerState<NewVisitorPassScreen> {
  final _formKey = GlobalKey<FormState>();
  final _visitorName = TextEditingController();
  final _duration = TextEditingController(text: '1');
  final _note = TextEditingController();
  DateTime _visitDate = DateUtils.dateOnly(DateTime.now());
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _visitorName.dispose();
    _duration.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickVisitDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _visitDate.isBefore(today) ? today : _visitDate,
      // The backend rejects past dates — don't offer them.
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
    );
    if (picked != null && mounted) {
      setState(() => _visitDate = DateUtils.dateOnly(picked));
    }
  }

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      await ref.read(visitorPassesRepositoryProvider).create(
            visitorName: _visitorName.text.trim(),
            visitDate: _visitDate,
            durationDays: int.parse(_duration.text.trim()),
            note: _note.text.trim(),
          );
      ref.invalidate(myVisitorPassesProvider);
      if (mounted) {
        Haptics.success();
        context.pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content:
                  Text('Visitor pass requested — the owner was notified')),
        );
      }
    } catch (e) {
      if (mounted) {
        Haptics.warning();
        setState(() {
          _submitting = false;
          _error = apiErrorMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Request visitor pass')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LabeledTextField(
                  label: 'Visitor name',
                  controller: _visitorName,
                  hint: 'e.g. Maria Santos',
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'A visitor name is required'
                      : null,
                ),
                const SizedBox(height: 16),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Visit date',
                        style: Theme.of(context).textTheme.labelMedium),
                    const SizedBox(height: 8),
                    InkWell(
                      onTap: _pickVisitDate,
                      borderRadius: BorderRadius.circular(8),
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          suffixIcon: Icon(Icons.event_outlined),
                        ),
                        child: Text(
                          formatDate(_visitDate),
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                LabeledTextField(
                  label: 'Duration (days)',
                  controller: _duration,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.next,
                  helper: 'Up to $_maxDurationDays days',
                  validator: (v) {
                    final n = int.tryParse((v ?? '').trim());
                    if (n == null || n < 1 || n > _maxDurationDays) {
                      return 'Enter 1–$_maxDurationDays days';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                LabeledTextField(
                  label: 'Note (optional)',
                  controller: _note,
                  hint: 'e.g. My cousin visiting for the fiesta',
                  textCapitalization: TextCapitalization.sentences,
                  maxLines: 3,
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  ErrorBanner(message: _error!),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _submitting ? null : _submit,
                  child: _submitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Request pass'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

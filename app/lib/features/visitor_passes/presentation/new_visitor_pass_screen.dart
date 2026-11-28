import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formats.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../../../l10n/l10n.dart';
import '../../rooms/presentation/widgets/date_pill_row.dart';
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
        final l10n = context.l10n;
        context.pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.visitorPassRequestedSnackbar)),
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
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppTopBar(title: l10n.visitorPassRequestTitle, close: true),
      bottomNavigationBar: BottomActions(
        children: [
          AppButton(
            label: l10n.visitorPassRequestButton,
            large: true,
            busy: _submitting,
            onPressed: _submit,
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
                LabeledTextField(
                  label: l10n.visitorPassNameFieldLabel,
                  controller: _visitorName,
                  hint: l10n.visitorPassNameFieldHint,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? l10n.visitorPassNameRequired
                      : null,
                ),
                Gaps.h16,
                DatePillRow(
                  label: l10n.visitorPassDateLabel,
                  value: formatDate(_visitDate),
                  onTap: _pickVisitDate,
                ),
                Gaps.h16,
                LabeledTextField(
                  label: l10n.visitorPassDurationFieldLabel,
                  controller: _duration,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.next,
                  helper: l10n.visitorPassDurationHelper(_maxDurationDays),
                  validator: (v) {
                    final n = int.tryParse((v ?? '').trim());
                    if (n == null || n < 1 || n > _maxDurationDays) {
                      return l10n.visitorPassDurationRangeError(
                          _maxDurationDays);
                    }
                    return null;
                  },
                ),
                Gaps.h16,
                LabeledTextField(
                  label: l10n.visitorPassNoteFieldLabel,
                  controller: _note,
                  hint: l10n.visitorPassNoteFieldHint,
                  textCapitalization: TextCapitalization.sentences,
                  maxLines: 3,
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

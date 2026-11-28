import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formats.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../../../core/widgets/list_row.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../l10n/l10n.dart';
import '../../bills/application/bills_providers.dart';
import '../../dashboard/application/dashboard_providers.dart';
import '../application/rooms_providers.dart';
import '../data/rooms_repository.dart';
import '../domain/models.dart';
import 'widgets/date_pill_row.dart';

/// Owner moves a tenant to another room (IMPROVEMENTS §7). Picks the target
/// room (full rooms disabled), the effective date and an optional new rent;
/// the server replaces the affected rent bill with a prorated close-out for
/// the old room plus a prorated bill for the new one, so the ledger stays
/// clean. Confirm-gated like every other money action.
class TransferRoomScreen extends ConsumerStatefulWidget {
  const TransferRoomScreen({super.key, required this.tenancyId});

  final String tenancyId;

  @override
  ConsumerState<TransferRoomScreen> createState() =>
      _TransferRoomScreenState();
}

class _TransferRoomScreenState extends ConsumerState<TransferRoomScreen> {
  final _formKey = GlobalKey<FormState>();
  final _rent = TextEditingController();
  bool _rentPrefilled = false;
  String? _selectedRoomId;
  RoomSummary? _selectedRoom;
  DateTime _effectiveDate = DateUtils.dateOnly(DateTime.now());
  bool _saving = false;
  String? _error;

  /// Matches the backend's maxDecimalPlaces: 2 validation.
  static final _amountPattern = RegExp(r'^\d+(\.\d{1,2})?$');

  @override
  void dispose() {
    _rent.dispose();
    super.dispose();
  }

  Future<void> _pickEffectiveDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _effectiveDate,
      // Server rule: within the current billing month or the next one —
      // earlier dates would rewrite settled history, later ones would bill
      // the in-between period wrong.
      firstDate: DateTime(now.year, now.month, 1),
      lastDate: DateTime(now.year, now.month + 2, 0),
    );
    if (picked != null && mounted) {
      setState(() => _effectiveDate = DateUtils.dateOnly(picked));
    }
  }

  Future<void> _submit(TenancyDetail detail) async {
    if (_saving) return;
    final l10n = context.l10n;
    final target = _selectedRoom;
    setState(() => _error = null);
    if (target == null) {
      setState(() => _error = l10n.transferPickRoomError);
      return;
    }
    if (!_formKey.currentState!.validate()) return;
    final newRent = parseAmount(_rent.text)!;

    // Confirm-gate: spell out the ledger treatment before anything moves.
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.transferConfirmTitle(detail.tenancy.tenantName)),
        content: Text(
          l10n.transferConfirmBody(
            detail.tenancy.tenantName,
            detail.roomName,
            target.name,
            formatDate(_effectiveDate),
            formatPeso(newRent),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.commonCancel),
          ),
          AppButton(
            label: l10n.transferAction,
            onPressed: () => Navigator.pop(dialogContext, true),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _saving = true);
    try {
      final summary = await ref.read(roomsRepositoryProvider).transferTenancy(
            widget.tenancyId,
            roomId: target.id,
            effectiveDate: _effectiveDate,
            newRent: newRent,
          );
      // Both rooms' occupancy, the tenancy, its bills and the KPIs all moved.
      ref.invalidate(tenancyDetailProvider(widget.tenancyId));
      ref.invalidate(tenancyBillsProvider(widget.tenancyId));
      ref.invalidate(ownerBillsProvider);
      ref.invalidate(roomDetailProvider(detail.tenancy.roomId));
      ref.invalidate(roomDetailProvider(target.id));
      ref.invalidate(roomsOverviewProvider);
      ref.invalidate(dashboardSummaryProvider);
      if (mounted) {
        Haptics.success();
        var message = l10n.transferSuccessSnack(
          detail.tenancy.tenantName,
          target.name,
        );
        if (summary.createdBills.isNotEmpty) {
          message += l10n.transferBillsIssuedSuffix(summary.createdBills.length);
        }
        if (summary.notes.isNotEmpty) {
          message += '\n${summary.notes.join('\n')}';
        }
        // Capture the root messenger so the snackbar survives the pop.
        final messenger = ScaffoldMessenger.of(context);
        context.pop();
        messenger.showSnackBar(SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 6),
        ));
      }
    } catch (e) {
      if (mounted) {
        Haptics.warning();
        setState(() {
          _saving = false;
          _error = apiErrorMessage(e, l10n);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(tenancyDetailProvider(widget.tenancyId));
    final overview = ref.watch(roomsOverviewProvider);
    final l10n = context.l10n;
    final loaded = detail.valueOrNull;
    return Scaffold(
      appBar: AppTopBar(title: l10n.transferRoomTitle, close: true),
      bottomNavigationBar: loaded == null || !overview.hasValue
          ? null
          : BottomActions(
              children: [
                AppButton(
                  label: l10n.transferRoomTitle,
                  large: true,
                  busy: _saving,
                  onPressed:
                      _selectedRoomId == null ? null : () => _submit(loaded),
                ),
              ],
            ),
      body: detail.when(
        loading: () => const SkeletonList(),
        error: (error, _) => ErrorRetryView(
          error: error,
          onRetry: () =>
              ref.invalidate(tenancyDetailProvider(widget.tenancyId)),
        ),
        data: (data) {
          if (!_rentPrefilled) {
            // Prefill once with the current rent; the owner overrides it only
            // when the new room charges differently.
            final rent = data.tenancy.monthlyRent;
            _rent.text = rent % 1 == 0
                ? rent.toStringAsFixed(0)
                : rent.toStringAsFixed(2);
            _rentPrefilled = true;
          }
          return overview.when(
            loading: () => const SkeletonList(),
            error: (error, _) => ErrorRetryView(
              error: error,
              onRetry: () => ref.invalidate(roomsOverviewProvider),
            ),
            data: (houses) => _buildForm(context, data, houses),
          );
        },
      ),
    );
  }

  Widget _buildForm(
    BuildContext context,
    TenancyDetail detail,
    List<HouseWithRooms> houses,
  ) {
    final colors = context.colors;
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final activeHouses = [
      for (final entry in houses)
        if (!entry.house.isArchived && entry.rooms.isNotEmpty) entry,
    ];
    final muted =
        theme.textTheme.bodySmall!.copyWith(color: colors.textSecondary);
    return SafeArea(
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
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Insets.xs),
                child: Text(
                  l10n.transferCurrentlyInLabel(
                    detail.tenancy.tenantName,
                    detail.roomName,
                    detail.houseName,
                    formatPeso(detail.tenancy.monthlyRent),
                  ),
                  style: theme.textTheme.bodyLarge,
                ),
              ),
              Gaps.h16,
              Padding(
                padding: const EdgeInsets.only(left: Insets.xs),
                child: Text(
                  l10n.transferNewRoomLabel,
                  style: theme.textTheme.titleSmall,
                ),
              ),
              for (final entry in activeHouses) ...[
                Gaps.h8,
                Padding(
                  padding: const EdgeInsets.only(left: Insets.xs),
                  child: Text(entry.house.name, style: muted),
                ),
                Gaps.h8,
                AppCard(
                  padding: const EdgeInsets.symmetric(vertical: Insets.sm),
                  child: Column(
                    children: [
                      for (final room in entry.rooms)
                        _roomRow(context, detail, room),
                    ],
                  ),
                ),
              ],
              Gaps.h16,
              DatePillRow(
                label: l10n.transferEffectiveDateLabel,
                value: formatDate(_effectiveDate),
                onTap: _pickEffectiveDate,
              ),
              Gaps.h16,
              LabeledTextField(
                label: l10n.transferNewRentLabel,
                controller: _rent,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                textInputAction: TextInputAction.done,
                validator: (v) {
                  // Tolerate human formatting ("1,500.50") before the
                  // backend's 2-decimal shape check.
                  final text = normalizeAmountText(v ?? '');
                  final n = double.tryParse(text);
                  if (n == null || n <= 0 || !_amountPattern.hasMatch(text)) {
                    return l10n.roomsInvalidAmountValidator;
                  }
                  return null;
                },
              ),
              Gaps.h8,
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Insets.xs),
                child: Text(l10n.transferProratedNote, style: muted),
              ),
              if (_error != null) ...[
                Gaps.h16,
                ErrorBanner(message: _error!),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// One selectable target room. The current room and full rooms can't be
  /// targets: they are muted and do not respond.
  Widget _roomRow(BuildContext context, TenancyDetail detail, RoomSummary room) {
    final colors = context.colors;
    final l10n = context.l10n;
    final isCurrent = room.id == detail.tenancy.roomId;
    final enabled = !isCurrent && !room.isFull;
    final selected = _selectedRoomId == room.id;
    return Semantics(
      selected: selected,
      enabled: enabled,
      child: ListRow(
        onTap: enabled
            ? () => setState(() {
                  _selectedRoomId = room.id;
                  _selectedRoom = room;
                })
            : null,
        title: l10n.transferRoomNameRate(
          room.name,
          formatPeso(room.monthlyRate),
        ),
        subtitle: isCurrent
            ? l10n.transferCurrentRoomLabel
            : room.isFull
                ? l10n.transferRoomFullLabel(room.occupied, room.capacity)
                : l10n.roomsOccupiedOfTotal(room.occupied, room.capacity),
        // Rooms that can't be picked show no radio at all.
        trailing: enabled
            ? Icon(
                selected ? Icons.check_circle : Icons.radio_button_unchecked,
                size: IconSizes.lg,
                color: selected ? colors.accent : colors.textSecondary,
              )
            : null,
      ),
    );
  }
}

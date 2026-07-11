import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formats.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../../../core/widgets/skeleton.dart';
import '../../bills/application/bills_providers.dart';
import '../../dashboard/application/dashboard_providers.dart';
import '../application/rooms_providers.dart';
import '../data/rooms_repository.dart';
import '../domain/models.dart';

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
    final target = _selectedRoom;
    setState(() => _error = null);
    if (target == null) {
      setState(() => _error = 'Pick the room to transfer into.');
      return;
    }
    if (!_formKey.currentState!.validate()) return;
    final newRent = parseAmount(_rent.text)!;

    // Confirm-gate: spell out the ledger treatment before anything moves.
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Transfer ${detail.tenancy.tenantName}?'),
        content: Text(
          'Moves ${detail.tenancy.tenantName} from ${detail.roomName} to '
          '${target.name} effective ${formatDate(_effectiveDate)}.\n\n'
          "Billing: that month's unpaid rent bill is replaced by a prorated "
          'close-out for ${detail.roomName} and a prorated bill for '
          '${target.name} at ${formatPeso(newRent)}/month. Bills that '
          'already have accepted payments are never changed. Following '
          'months bill at the new rent.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Transfer'),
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
        var message =
            '${detail.tenancy.tenantName} transferred to ${target.name}';
        if (summary.createdBills.isNotEmpty) {
          message += ' · ${summary.createdBills.length} bill(s) issued';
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
          _error = apiErrorMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(tenancyDetailProvider(widget.tenancyId));
    final overview = ref.watch(roomsOverviewProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Transfer room')),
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
    final activeHouses = [
      for (final entry in houses)
        if (!entry.house.isArchived && entry.rooms.isNotEmpty) entry,
    ];
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${detail.tenancy.tenantName} · currently in '
                '${detail.roomName} (${detail.houseName}) at '
                '${formatPeso(detail.tenancy.monthlyRent)}/month',
                style: theme.textTheme.bodyMedium!
                    .copyWith(color: colors.textSecondary),
              ),
              const SizedBox(height: 16),
              Text('New room', style: theme.textTheme.labelMedium),
              for (final entry in activeHouses) ...[
                const SizedBox(height: 8),
                Text(
                  entry.house.name,
                  style: theme.textTheme.bodySmall!
                      .copyWith(color: colors.textSecondary),
                ),
                for (final room in entry.rooms)
                  ListTile(
                    // The current room and full rooms can't be targets.
                    enabled:
                        room.id != detail.tenancy.roomId && !room.isFull,
                    selected: _selectedRoomId == room.id,
                    onTap: () => setState(() {
                      _selectedRoomId = room.id;
                      _selectedRoom = room;
                    }),
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text(
                      '${room.name} · ${formatPeso(room.monthlyRate)}/month',
                    ),
                    subtitle: Text(
                      room.id == detail.tenancy.roomId
                          ? 'Current room'
                          : room.isFull
                              ? 'Full (${room.occupied}/${room.capacity})'
                              : '${room.occupied}/${room.capacity} occupied',
                    ),
                    trailing: _selectedRoomId == room.id
                        ? Icon(Icons.check_circle, color: colors.accent)
                        : Icon(Icons.radio_button_unchecked,
                            color: colors.divider),
                  ),
              ],
              const SizedBox(height: 16),
              Text('Effective date', style: theme.textTheme.labelMedium),
              const SizedBox(height: 8),
              InkWell(
                onTap: _pickEffectiveDate,
                borderRadius: BorderRadius.circular(8),
                child: InputDecorator(
                  decoration: const InputDecoration(
                    suffixIcon: Icon(Icons.event_outlined),
                  ),
                  child: Text(
                    formatDate(_effectiveDate),
                    style: theme.textTheme.bodyLarge,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              LabeledTextField(
                label: 'New monthly rent (₱)',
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
                    return 'Enter a valid amount';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 8),
              Text(
                "The old room is billed up to the day before the transfer; "
                'the new room from the transfer date — both prorated by '
                'days of use.',
                style: theme.textTheme.bodySmall!
                    .copyWith(color: colors.textSecondary),
              ),
              if (_error != null) ...[
                const SizedBox(height: 16),
                ErrorBanner(message: _error!),
              ],
              const SizedBox(height: 24),
              FilledButton(
                onPressed:
                    _saving || _selectedRoomId == null
                        ? null
                        : () => _submit(detail),
                child: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Text('Transfer room'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

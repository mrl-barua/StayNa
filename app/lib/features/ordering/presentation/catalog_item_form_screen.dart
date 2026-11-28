import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../l10n/l10n.dart';
import '../application/ordering_providers.dart';
import '../data/ordering_repository.dart';
import '../domain/models.dart';
import 'owner_catalog_screen.dart';

class CatalogItemFormScreen extends ConsumerWidget {
  const CatalogItemFormScreen({
    required this.houseId,
    this.existing,
    super.key,
  });

  final String houseId;
  final CatalogItem? existing; // null = create

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (existing != null) {
      return _CatalogItemForm(houseId: houseId, existing: existing);
    }
    // The edit route opened by URL carries no item (the router only passes
    // `extra`), so resolve it from the id — otherwise it would silently turn
    // into a create form and save a duplicate.
    final itemId = GoRouterState.of(context).pathParameters['itemId'];
    if (itemId == null) return _CatalogItemForm(houseId: houseId);
    final l10n = context.l10n;
    Widget shell(Widget body) => Scaffold(
          appBar: AppTopBar(title: l10n.catalogEditItemTitle, close: true),
          body: body,
        );
    return ref.watch(ownerCatalogProvider(houseId)).when(
          loading: () => shell(const SkeletonList(rows: 4)),
          error: (e, _) => shell(
            ErrorRetryView(
              error: e,
              onRetry: () => ref.invalidate(ownerCatalogProvider(houseId)),
            ),
          ),
          data: (items) {
            final item = items.where((i) => i.id == itemId).firstOrNull;
            return item == null
                ? shell(
                    EmptyStateView(
                      title: l10n.catalogItemNotFoundTitle,
                      message: l10n.catalogItemNotFoundMessage,
                    ),
                  )
                : _CatalogItemForm(houseId: houseId, existing: item);
          },
        );
  }
}

class _CatalogItemForm extends ConsumerStatefulWidget {
  const _CatalogItemForm({required this.houseId, this.existing});

  final String houseId;
  final CatalogItem? existing;

  @override
  ConsumerState<_CatalogItemForm> createState() => _CatalogItemFormState();
}

class _CatalogItemFormState extends ConsumerState<_CatalogItemForm> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name =
      TextEditingController(text: widget.existing?.name ?? '');
  late final TextEditingController _price = TextEditingController(
    text: widget.existing == null
        ? ''
        : widget.existing!.price.toStringAsFixed(2),
  );
  late final TextEditingController _category =
      TextEditingController(text: widget.existing?.category ?? '');
  late final TextEditingController _stockCount = TextEditingController(
    text: widget.existing?.stockCount?.toString() ?? '',
  );
  late final TextEditingController _promoPrice = TextEditingController(
    text: widget.existing?.promoPrice?.toStringAsFixed(2) ?? '',
  );
  // Kept as plain dates internally (server sends/expects full datetimes —
  // see `_save`'s end-of-day conversion below).
  late DateTime? _promoStartsAt = widget.existing?.promoStartsAt == null
      ? null
      : DateUtils.dateOnly(widget.existing!.promoStartsAt!);
  late DateTime? _promoEndsAt = widget.existing?.promoEndsAt == null
      ? null
      : DateUtils.dateOnly(widget.existing!.promoEndsAt!);
  bool _busy = false;

  static final _priceRe = RegExp(r'^\d{1,8}(\.\d{1,2})?$');

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _category.dispose();
    _stockCount.dispose();
    _promoPrice.dispose();
    super.dispose();
  }

  String? _validateStockCount(String? v) {
    final s = (v ?? '').trim();
    if (s.isEmpty) return null;
    final n = int.tryParse(s);
    if (n == null || n < 0) return context.l10n.catalogStockCountInvalid;
    return null;
  }

  String? _validatePromoPrice(String? v) {
    final l10n = context.l10n;
    final s = (v ?? '').trim();
    if (s.isEmpty) return null;
    if (!_priceRe.hasMatch(s)) return l10n.catalogInvalidPriceError;
    final promo = double.parse(s);
    if (promo <= 0) return l10n.catalogPriceMustBePositive;
    final priceText = _price.text.trim();
    final price = _priceRe.hasMatch(priceText) ? double.parse(priceText) : null;
    if (price != null && promo >= price) {
      return l10n.catalogPromoPriceTooHigh;
    }
    return null;
  }

  Future<void> _pickPromoStartsAt() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _promoStartsAt ?? today,
      firstDate: today.subtract(const Duration(days: 365)),
      lastDate: today.add(const Duration(days: 730)),
    );
    if (picked != null && mounted) {
      setState(() => _promoStartsAt = DateUtils.dateOnly(picked));
    }
  }

  Future<void> _pickPromoEndsAt() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _promoEndsAt ?? _promoStartsAt ?? today,
      firstDate: today.subtract(const Duration(days: 365)),
      lastDate: today.add(const Duration(days: 730)),
    );
    if (picked != null && mounted) {
      setState(() => _promoEndsAt = DateUtils.dateOnly(picked));
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final repo = ref.read(orderingRepositoryProvider);
    final name = _name.text.trim();
    final price = _price.text.trim();
    final category = _category.text.trim();
    final stockText = _stockCount.text.trim();
    final stockValue = stockText.isEmpty ? null : int.parse(stockText);
    final promoText = _promoPrice.text.trim();
    final hasPromo = promoText.isNotEmpty;
    // A promo's end date covers the whole day, so it doesn't lapse at
    // midnight of the day the owner picked.
    final promoEndsAt = _promoEndsAt
        ?.add(const Duration(hours: 23, minutes: 59, seconds: 59));
    try {
      if (widget.existing == null) {
        await repo.createItem(
          widget.houseId,
          name: name,
          price: price,
          category: category.isEmpty ? null : category,
          stockCount: stockValue,
          promoPrice: hasPromo ? promoText : null,
          promoStartsAt: hasPromo ? _promoStartsAt : null,
          promoEndsAt: hasPromo ? promoEndsAt : null,
        );
      } else {
        // Emptying a previously tracked field must send an explicit `null`
        // to revert to untracked; leaving it empty when it was already
        // untracked is simply "no change" (mirrors the deposit/advance
        // emptied-field convention, adapted for a real null on the wire).
        final clearing = stockValue == null && widget.existing!.stockCount != null;
        final clearingPromo = !hasPromo && widget.existing!.promoPrice != null;
        await repo.updateItem(
          widget.existing!.id,
          name: name,
          price: price,
          category: category.isEmpty ? null : category,
          stockCount: stockValue,
          clearStockCount: clearing,
          promoPrice: hasPromo ? promoText : null,
          promoStartsAt: hasPromo ? _promoStartsAt : null,
          promoEndsAt: hasPromo ? promoEndsAt : null,
          clearPromo: clearingPromo,
        );
      }
      ref.invalidate(ownerCatalogProvider(widget.houseId));
      if (mounted) context.pop();
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(apiErrorMessage(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _archive() async {
    if (await archiveCatalogItem(context, ref, widget.existing!) && mounted) {
      context.pop();
    }
  }

  // A raw TextFormField: LabeledTextField exposes neither inputFormatters nor
  // a prefix.
  Widget _priceField({
    required String label,
    required TextEditingController controller,
    required String? Function(String?) validator,
    String? helper,
    TextInputAction action = TextInputAction.next,
    ValueChanged<String>? onChanged,
    ValueChanged<String>? onSubmitted,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _FieldLabel(label),
        TextFormField(
          controller: controller,
          decoration: InputDecoration(
            prefixText: '₱ ',
            helperText: helper,
            helperMaxLines: 3,
            errorMaxLines: 3,
          ),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: action,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
          ],
          style: Theme.of(context).textTheme.bodyLarge,
          validator: validator,
          onChanged: onChanged,
          onFieldSubmitted: onSubmitted,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppTopBar(
        title: editing ? l10n.catalogEditItemTitle : l10n.catalogAddItem,
        close: true,
      ),
      bottomNavigationBar: BottomActions(
        children: [
          if (editing)
            AppButton(
              label: l10n.catalogArchiveAction,
              kind: AppButtonKind.danger,
              large: true,
              onPressed: _busy ? null : _archive,
            ),
          AppButton(
            label: editing ? l10n.catalogSaveChanges : l10n.catalogAddItem,
            large: true,
            busy: _busy,
            onPressed: _save,
          ),
        ],
      ),
      body: Form(
        key: _form,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            Insets.lg,
            Insets.sm,
            Insets.lg,
            navBarInset(context),
          ),
          children: [
            LabeledTextField(
              label: l10n.fieldNameLabel,
              controller: _name,
              hint: l10n.catalogNameHint,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? l10n.catalogFieldRequired
                  : null,
            ),
            Gaps.h16,
            _priceField(
              label: l10n.catalogPriceLabel,
              controller: _price,
              validator: (v) {
                final s = (v ?? '').trim();
                if (!_priceRe.hasMatch(s)) return l10n.catalogInvalidPriceError;
                if (double.parse(s) <= 0) {
                  return l10n.catalogPriceMustBePositive;
                }
                return null;
              },
            ),
            Gaps.h16,
            LabeledTextField(
              label: l10n.catalogCategoryLabel,
              controller: _category,
              hint: l10n.catalogCategoryHint,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
            ),
            Gaps.h16,
            LabeledTextField(
              label: l10n.catalogStockCountLabel,
              controller: _stockCount,
              hint: l10n.catalogStockCountHint,
              helper: l10n.catalogStockCountHelper,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              validator: _validateStockCount,
            ),
            Gaps.h16,
            _priceField(
              label: l10n.catalogPromoPriceLabel,
              controller: _promoPrice,
              helper: l10n.catalogPromoPriceHelper,
              action: TextInputAction.done,
              validator: _validatePromoPrice,
              onChanged: (_) => _form.currentState?.validate(),
              onSubmitted: (_) => _save(),
            ),
            Gaps.h16,
            _PromoDateField(
              label: l10n.catalogPromoStartsLabel,
              date: _promoStartsAt,
              onPick: _pickPromoStartsAt,
              onClear: () => setState(() => _promoStartsAt = null),
            ),
            Gaps.h16,
            _PromoDateField(
              label: l10n.catalogPromoEndsLabel,
              date: _promoEndsAt,
              onPick: _pickPromoEndsAt,
              onClear: () => setState(() => _promoEndsAt = null),
            ),
          ],
        ),
      ),
    );
  }
}

/// Field label matching LabeledTextField's: 14/600, above the pill.
class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: Insets.xs, bottom: Insets.sm),
      child: Text(text, style: Theme.of(context).textTheme.titleSmall),
    );
  }
}

/// A tappable date pill (open-ended when [date] is null) with a clear button
/// once a date is picked.
class _PromoDateField extends StatelessWidget {
  const _PromoDateField({
    required this.label,
    required this.date,
    required this.onPick,
    required this.onClear,
  });

  final String label;
  final DateTime? date;
  final VoidCallback onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _FieldLabel(label),
        InkWell(
          onTap: onPick,
          borderRadius: AppRadius.pill,
          child: InputDecorator(
            decoration: InputDecoration(
              suffixIcon: date == null
                  ? const Icon(Icons.event_outlined, size: IconSizes.md)
                  : IconButton(
                      icon: const Icon(Icons.close, size: IconSizes.md),
                      tooltip: l10n.catalogClearDate,
                      onPressed: onClear,
                    ),
            ),
            child: Text(
              date == null ? l10n.orderNoneOption : formatDate(date!),
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ),
        ),
      ],
    );
  }
}

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../application/ordering_providers.dart';
import '../data/ordering_repository.dart';
import '../domain/models.dart';

class CatalogItemFormScreen extends ConsumerStatefulWidget {
  const CatalogItemFormScreen({
    required this.houseId,
    this.existing,
    super.key,
  });

  final String houseId;
  final CatalogItem? existing; // null = create

  @override
  ConsumerState<CatalogItemFormScreen> createState() =>
      _CatalogItemFormScreenState();
}

class _CatalogItemFormScreenState
    extends ConsumerState<CatalogItemFormScreen> {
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
  bool _busy = false;

  static final _priceRe = RegExp(r'^\d{1,8}(\.\d{1,2})?$');

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _category.dispose();
    _stockCount.dispose();
    super.dispose();
  }

  String? _validateStockCount(String? v) {
    final s = (v ?? '').trim();
    if (s.isEmpty) return null;
    final n = int.tryParse(s);
    if (n == null || n < 0) return 'Enter a whole number, 0 or more';
    return null;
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
    try {
      if (widget.existing == null) {
        await repo.createItem(
          widget.houseId,
          name: name,
          price: price,
          category: category.isEmpty ? null : category,
          stockCount: stockValue,
        );
      } else {
        // Emptying a previously tracked field must send an explicit `null`
        // to revert to untracked; leaving it empty when it was already
        // untracked is simply "no change" (mirrors the deposit/advance
        // emptied-field convention, adapted for a real null on the wire).
        final clearing = stockValue == null && widget.existing!.stockCount != null;
        await repo.updateItem(
          widget.existing!.id,
          name: name,
          price: price,
          category: category.isEmpty ? null : category,
          stockCount: stockValue,
          clearStockCount: clearing,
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

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
    return Scaffold(
      appBar: AppBar(title: Text(editing ? 'Edit item' : 'Add item')),
      body: Form(
        key: _form,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            LabeledTextField(
              label: 'Name',
              controller: _name,
              hint: 'e.g. Mineral water 500ml',
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
            const SizedBox(height: 16),
            // Price field uses TextFormField directly to support inputFormatters
            // and prefixText, which LabeledTextField does not expose.
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Price',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _price,
                  decoration: const InputDecoration(prefixText: '₱ '),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textInputAction: TextInputAction.next,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                  ],
                  style: Theme.of(context).textTheme.bodyLarge,
                  validator: (v) {
                    final s = (v ?? '').trim();
                    if (!_priceRe.hasMatch(s)) return 'Enter a valid price';
                    if (double.parse(s) <= 0) {
                      return 'Must be greater than zero';
                    }
                    return null;
                  },
                ),
              ],
            ),
            const SizedBox(height: 16),
            LabeledTextField(
              label: 'Category (optional)',
              controller: _category,
              hint: 'e.g. Food, Load, Water',
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 16),
            LabeledTextField(
              label: 'Stock count (optional)',
              controller: _stockCount,
              hint: 'e.g. 20',
              helper: 'Leave empty for unlimited',
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              validator: _validateStockCount,
              onFieldSubmitted: (_) => _save(),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(editing ? 'Save changes' : 'Add item'),
            ),
          ],
        ),
      ),
    );
  }
}

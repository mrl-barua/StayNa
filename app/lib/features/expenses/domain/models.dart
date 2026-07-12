import '../../../core/utils/formats.dart';
import '../../../l10n/gen/app_localizations.dart';

/// A house expense's kind, for the owner's per-house expense log and the P&L
/// report's category breakdown.
enum ExpenseCategory {
  repairs,
  utilities,
  supplies,
  taxes,
  other;

  static ExpenseCategory fromApi(String value) => switch (value) {
        'REPAIRS' => ExpenseCategory.repairs,
        'UTILITIES' => ExpenseCategory.utilities,
        'SUPPLIES' => ExpenseCategory.supplies,
        'TAXES' => ExpenseCategory.taxes,
        _ => ExpenseCategory.other,
      };

  String get api => switch (this) {
        ExpenseCategory.repairs => 'REPAIRS',
        ExpenseCategory.utilities => 'UTILITIES',
        ExpenseCategory.supplies => 'SUPPLIES',
        ExpenseCategory.taxes => 'TAXES',
        ExpenseCategory.other => 'OTHER',
      };

  /// Display name. Takes [l10n] since this domain enum has no BuildContext
  /// of its own — callers pass `context.l10n`.
  String label(AppLocalizations l10n) => switch (this) {
        ExpenseCategory.repairs => l10n.expensesCategoryRepairs,
        ExpenseCategory.utilities => l10n.expensesCategoryUtilities,
        ExpenseCategory.supplies => l10n.expensesCategorySupplies,
        ExpenseCategory.taxes => l10n.expensesCategoryTaxes,
        ExpenseCategory.other => l10n.expensesCategoryOther,
      };
}

/// An owner-recorded house expense (repairs, utilities, supplies, taxes, ...)
/// — the per-house expense log that nets against revenue in the P&L report.
class Expense {
  const Expense({
    required this.id,
    required this.houseId,
    required this.category,
    required this.amount,
    required this.incurredOn,
    required this.note,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Expense.fromJson(Map<String, dynamic> json) => Expense(
        id: json['id'] as String,
        houseId: json['houseId'] as String,
        category: ExpenseCategory.fromApi(json['category'] as String),
        amount: parseDecimal(json['amount']),
        incurredOn: DateTime.parse(json['incurredOn'] as String),
        note: json['note'] as String?,
        createdAt: DateTime.parse(json['createdAt'] as String),
        updatedAt: DateTime.parse(json['updatedAt'] as String),
      );

  final String id;
  final String houseId;
  final ExpenseCategory category;
  final double amount;
  final DateTime incurredOn;
  final String? note;
  final DateTime createdAt;
  final DateTime updatedAt;
}

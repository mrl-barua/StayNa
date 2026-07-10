import 'package:boarding_house/core/utils/cursor_page.dart';
import 'package:boarding_house/features/bills/data/bills_repository.dart';
import 'package:boarding_house/features/bills/domain/models.dart';
import 'package:boarding_house/features/bills/domain/owner_bill.dart';
import 'package:image_picker/image_picker.dart';

Bill makeBill({
  String id = 'b1',
  BillType type = BillType.extra,
  String description = 'Electricity',
  double amount = 500,
  DateTime? dueDate,
  BillStatus status = BillStatus.unpaid,
  double approvedTotal = 0,
  double pendingTotal = 0,
}) =>
    Bill(
      id: id,
      type: type,
      description: description,
      amount: amount,
      dueDate: dueDate ?? DateTime(2026, 7, 10),
      status: status,
      approvedTotal: approvedTotal,
      pendingTotal: pendingTotal,
      payments: const [],
    );

/// Hand-written fake (no mocking lib in this repo). Configure the *Result
/// fields, then assert on the recorded *Call records.
class FakeBillsRepository implements BillsRepository {
  List<Bill> tenancyBillsResult = [];
  Bill? billDetailResult;
  Object? error;

  ({String tenancyId, String description, double amount, DateTime dueDate})?
      createChargeCall;
  ({String billId, String reason})? voidBillCall;
  ({String billId, double amount})? submitPaymentCall;

  /// Number of times [createCharge] has been invoked. Useful for asserting
  /// re-entry guards prevent duplicate submissions.
  int createChargeCallCount = 0;

  /// When set, [createCharge] awaits this future (after incrementing
  /// [createChargeCallCount]) before completing, letting tests hold a save
  /// "in flight" to exercise double-submit guards.
  Future<void>? createChargeGate;

  @override
  Future<List<Bill>> tenancyBills(String tenancyId) async {
    if (error != null) throw error!;
    return tenancyBillsResult;
  }

  @override
  Future<Bill> createCharge(
    String tenancyId, {
    required String description,
    required double amount,
    required DateTime dueDate,
  }) async {
    createChargeCallCount++;
    if (createChargeGate != null) await createChargeGate;
    if (error != null) throw error!;
    createChargeCall = (
      tenancyId: tenancyId,
      description: description,
      amount: amount,
      dueDate: dueDate,
    );
    return makeBill(description: description, amount: amount, dueDate: dueDate);
  }

  @override
  Future<void> voidBill(String billId, {required String reason}) async {
    if (error != null) throw error!;
    voidBillCall = (billId: billId, reason: reason);
  }

  @override
  Future<Bill> billDetail(String billId) async =>
      billDetailResult ?? makeBill(id: billId);

  @override
  Future<CursorPage<Bill>> myBills({String? cursor, int? limit}) async =>
      const CursorPage(items: []);

  @override
  Future<CursorPage<OwnerBill>> ownerBills({
    BillStatus? status,
    String? cursor,
    int? limit,
  }) async =>
      const CursorPage(items: []);

  @override
  Future<void> submitPayment(
    String billId, {
    required double amount,
    required XFile proof,
  }) async {
    if (error != null) throw error!;
    submitPaymentCall = (billId: billId, amount: amount);
  }
}

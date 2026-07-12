import 'package:flutter/material.dart';

import '../../auth/domain/auth_user.dart';

/// Notification families, mapped from the backend `type` string. Each one
/// carries an icon and knows where a tap should land for a given role. New
/// server types fall back to [NotificationKind.other] (a bell, no target).
enum NotificationKind {
  paymentSubmitted, // owner: a tenant uploaded proof
  paymentDecided, // tenant: proof accepted/rejected
  ticketCreated, // owner: a tenant filed a ticket
  ticketUpdated, // tenant: owner moved the lifecycle
  ticketCommented, // either party: new comment
  billDueSoon, // tenant: due in a few days
  billDueToday, // tenant: due today
  billOverdue, // tenant: lapsed
  downgradeRequested, // admin: an owner asked to move to a lower tier
  subscriptionCancelled, // admin: an owner cancelled at period end
  subscriptionEnded, // owner: a cancelled subscription lapsed to Free
  orderRefunded, // tenant: owner refunded a confirmed order
  other;

  static NotificationKind fromApi(String type) => switch (type) {
        'PAYMENT_SUBMITTED' => NotificationKind.paymentSubmitted,
        'PAYMENT_DECIDED' => NotificationKind.paymentDecided,
        'TICKET_CREATED' => NotificationKind.ticketCreated,
        'TICKET_UPDATED' => NotificationKind.ticketUpdated,
        'TICKET_COMMENTED' => NotificationKind.ticketCommented,
        'BILL_DUE_SOON' => NotificationKind.billDueSoon,
        'BILL_DUE_TODAY' => NotificationKind.billDueToday,
        'BILL_OVERDUE' => NotificationKind.billOverdue,
        'DOWNGRADE_REQUESTED' => NotificationKind.downgradeRequested,
        'SUBSCRIPTION_CANCELLED' => NotificationKind.subscriptionCancelled,
        'SUBSCRIPTION_ENDED' => NotificationKind.subscriptionEnded,
        'ORDER_REFUNDED' => NotificationKind.orderRefunded,
        _ => NotificationKind.other,
      };

  IconData get icon => switch (this) {
        NotificationKind.paymentSubmitted => Icons.receipt_outlined,
        NotificationKind.paymentDecided => Icons.fact_check_outlined,
        NotificationKind.ticketCreated => Icons.support_agent_outlined,
        NotificationKind.ticketUpdated => Icons.timelapse,
        NotificationKind.ticketCommented => Icons.chat_bubble_outline,
        NotificationKind.billDueSoon => Icons.event_outlined,
        NotificationKind.billDueToday => Icons.event_available_outlined,
        NotificationKind.billOverdue => Icons.event_busy_outlined,
        NotificationKind.downgradeRequested => Icons.trending_down,
        NotificationKind.subscriptionCancelled => Icons.cancel_outlined,
        NotificationKind.subscriptionEnded => Icons.workspace_premium_outlined,
        NotificationKind.orderRefunded => Icons.replay_outlined,
        NotificationKind.other => Icons.notifications_outlined,
      };
}

/// One in-app notification row. The `payload` carries the ids a tap routes to
/// (ticketId / billId), so the list itself never re-fetches the target.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.payload,
    required this.readAt,
    required this.createdAt,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    final readAt = json['readAt'] as String?;
    return AppNotification(
      id: json['id'] as String,
      kind: NotificationKind.fromApi(json['type'] as String),
      title: json['title'] as String,
      body: json['body'] as String,
      payload: (json['payload'] as Map<String, dynamic>?) ?? const {},
      readAt: readAt == null ? null : DateTime.parse(readAt),
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }

  final String id;
  final NotificationKind kind;
  final String title;
  final String body;
  final Map<String, dynamic> payload;
  final DateTime? readAt;
  final DateTime createdAt;

  bool get isUnread => readAt == null;

  String? get _ticketId => payload['ticketId'] as String?;
  String? get _billId => payload['billId'] as String?;
  String? get _paymentId => payload['paymentId'] as String?;

  /// Where a tap should navigate for [role], or null if there is nothing to
  /// open. Payment-submitted lands the owner directly on the review screen,
  /// which fetches the submission by id when opened cold (no object in hand).
  String? targetRoute(UserRole role) {
    final ticketId = _ticketId;
    if (ticketId != null) {
      return role == UserRole.owner
          ? '/o/tickets/ticket/$ticketId'
          : '/t/tickets/ticket/$ticketId';
    }
    if (kind == NotificationKind.paymentSubmitted) {
      final paymentId = _paymentId;
      if (role == UserRole.owner) {
        return paymentId != null
            ? '/o/payments/review/$paymentId'
            : '/o/payments';
      }
      return null;
    }
    final billId = _billId;
    if (billId != null && role == UserRole.tenant) {
      return '/t/bills/bill/$billId';
    }
    if (kind == NotificationKind.subscriptionEnded && role == UserRole.owner) {
      return '/o/dashboard';
    }
    return null;
  }
}

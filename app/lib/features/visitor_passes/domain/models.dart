/// Lifecycle: PENDING → APPROVED/DENIED (owner) or CANCELLED (tenant, while
/// still pending).
enum VisitorPassStatus {
  pending,
  approved,
  denied,
  cancelled;

  static VisitorPassStatus fromApi(String value) => switch (value) {
        'APPROVED' => VisitorPassStatus.approved,
        'DENIED' => VisitorPassStatus.denied,
        'CANCELLED' => VisitorPassStatus.cancelled,
        _ => VisitorPassStatus.pending,
      };

  String get api => switch (this) {
        VisitorPassStatus.pending => 'PENDING',
        VisitorPassStatus.approved => 'APPROVED',
        VisitorPassStatus.denied => 'DENIED',
        VisitorPassStatus.cancelled => 'CANCELLED',
      };

  String get label => switch (this) {
        VisitorPassStatus.pending => 'Pending',
        VisitorPassStatus.approved => 'Approved',
        VisitorPassStatus.denied => 'Denied',
        VisitorPassStatus.cancelled => 'Cancelled',
      };
}

/// A visitor pass as either party sees it. Owner list responses carry the
/// tenancy/room/house context (the tickets treatment).
class VisitorPass {
  const VisitorPass({
    required this.id,
    required this.visitorName,
    required this.visitDate,
    required this.durationDays,
    required this.note,
    required this.status,
    required this.decisionNote,
    required this.decidedAt,
    required this.createdAt,
    required this.tenantName,
    required this.roomName,
    required this.houseName,
  });

  factory VisitorPass.fromJson(Map<String, dynamic> json) {
    final tenancy = json['tenancy'] as Map<String, dynamic>?;
    final room = tenancy?['room'] as Map<String, dynamic>?;
    return VisitorPass(
      id: json['id'] as String,
      visitorName: json['visitorName'] as String,
      visitDate: DateTime.parse(json['visitDate'] as String),
      durationDays: json['durationDays'] as int,
      note: json['note'] as String?,
      status: VisitorPassStatus.fromApi(json['status'] as String),
      decisionNote: json['decisionNote'] as String?,
      decidedAt: json['decidedAt'] == null
          ? null
          : DateTime.parse(json['decidedAt'] as String),
      createdAt: DateTime.parse(json['createdAt'] as String),
      tenantName: tenancy?['tenantName'] as String?,
      roomName: room?['name'] as String?,
      houseName: (room?['house'] as Map<String, dynamic>?)?['name'] as String?,
    );
  }

  final String id;
  final String visitorName;
  final DateTime visitDate;
  final int durationDays;
  final String? note;
  final VisitorPassStatus status;
  final String? decisionNote;
  final DateTime? decidedAt;
  final DateTime createdAt;
  final String? tenantName;
  final String? roomName;
  final String? houseName;

  bool get isPending => status == VisitorPassStatus.pending;

  /// "2 days" / "1 day", for row subtitles.
  String get durationLabel =>
      durationDays == 1 ? '1 day' : '$durationDays days';
}

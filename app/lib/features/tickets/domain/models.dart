enum TicketCategory {
  maintenance,
  neighbor,
  billing,
  other;

  static TicketCategory fromApi(String value) => switch (value) {
        'MAINTENANCE' => TicketCategory.maintenance,
        'NEIGHBOR' => TicketCategory.neighbor,
        'BILLING' => TicketCategory.billing,
        _ => TicketCategory.other,
      };

  String get api => switch (this) {
        TicketCategory.maintenance => 'MAINTENANCE',
        TicketCategory.neighbor => 'NEIGHBOR',
        TicketCategory.billing => 'BILLING',
        TicketCategory.other => 'OTHER',
      };

  String get label => switch (this) {
        TicketCategory.maintenance => 'Maintenance',
        TicketCategory.neighbor => 'Neighbor / noise',
        TicketCategory.billing => 'Billing',
        TicketCategory.other => 'Other',
      };
}

/// Lifecycle (DESIGN.md): open → in progress → resolved.
enum TicketStatus {
  open,
  inProgress,
  resolved;

  static TicketStatus fromApi(String value) => switch (value) {
        'IN_PROGRESS' => TicketStatus.inProgress,
        'RESOLVED' => TicketStatus.resolved,
        _ => TicketStatus.open,
      };

  String get api => switch (this) {
        TicketStatus.open => 'OPEN',
        TicketStatus.inProgress => 'IN_PROGRESS',
        TicketStatus.resolved => 'RESOLVED',
      };

  String get label => switch (this) {
        TicketStatus.open => 'Open',
        TicketStatus.inProgress => 'In progress',
        TicketStatus.resolved => 'Resolved',
      };
}

class TicketComment {
  const TicketComment({
    required this.id,
    required this.authorName,
    required this.isOwner,
    required this.body,
    required this.createdAt,
  });

  factory TicketComment.fromJson(Map<String, dynamic> json) {
    final author = json['author'] as Map<String, dynamic>;
    return TicketComment(
      id: json['id'] as String,
      authorName: author['name'] as String,
      isOwner: author['role'] == 'OWNER',
      body: json['body'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }

  final String id;
  final String authorName;
  final bool isOwner;
  final String body;
  final DateTime createdAt;
}

/// A ticket as either party sees it. List responses carry counts only;
/// detail responses also carry photos and the comment thread.
class Ticket {
  const Ticket({
    required this.id,
    required this.category,
    required this.title,
    required this.description,
    required this.status,
    required this.createdAt,
    required this.photoPaths,
    required this.comments,
    required this.commentCount,
    required this.tenantName,
    required this.roomName,
    required this.houseName,
  });

  factory Ticket.fromJson(Map<String, dynamic> json) {
    final tenancy = json['tenancy'] as Map<String, dynamic>?;
    final room = tenancy?['room'] as Map<String, dynamic>?;
    final count = json['_count'] as Map<String, dynamic>?;
    final comments = [
      for (final comment in (json['comments'] as List? ?? []))
        TicketComment.fromJson(comment as Map<String, dynamic>),
    ];
    return Ticket(
      id: json['id'] as String,
      category: TicketCategory.fromApi(json['category'] as String),
      title: json['title'] as String,
      description: json['description'] as String,
      status: TicketStatus.fromApi(json['status'] as String),
      createdAt: DateTime.parse(json['createdAt'] as String),
      photoPaths: [
        for (final photo in (json['photos'] as List? ?? []))
          (photo as Map<String, dynamic>)['path'] as String,
      ],
      comments: comments,
      commentCount: (count?['comments'] as int?) ?? comments.length,
      tenantName: tenancy?['tenantName'] as String?,
      roomName: room?['name'] as String?,
      houseName: (room?['house'] as Map<String, dynamic>?)?['name'] as String?,
    );
  }

  final String id;
  final TicketCategory category;
  final String title;
  final String description;
  final TicketStatus status;
  final DateTime createdAt;
  final List<String> photoPaths;
  final List<TicketComment> comments;
  final int commentCount;
  final String? tenantName;
  final String? roomName;
  final String? houseName;

  bool get isResolved => status == TicketStatus.resolved;
}

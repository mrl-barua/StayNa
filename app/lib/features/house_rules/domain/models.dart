/// One house rule as the owner defined it. Ordering is server-side
/// (`sortOrder` ascending); the lists arrive already sorted.
class HouseRule {
  const HouseRule({
    required this.id,
    required this.houseId,
    required this.title,
    required this.body,
    required this.sortOrder,
  });

  factory HouseRule.fromJson(Map<String, dynamic> json) => HouseRule(
        id: json['id'] as String,
        houseId: json['houseId'] as String,
        title: json['title'] as String,
        body: json['body'] as String,
        sortOrder: json['sortOrder'] as int? ?? 0,
      );

  final String id;
  final String houseId;
  final String title;
  final String body;
  final int sortOrder;
}

/// The tenant read: the rules of the house behind the caller's active tenancy
/// plus whether/when that tenancy acknowledged them. `rules` is empty when the
/// account has no active tenancy (the screen shows the empty state).
class TenantHouseRules {
  const TenantHouseRules({required this.rules, this.acknowledgedAt});

  factory TenantHouseRules.fromJson(Map<String, dynamic> json) {
    final acknowledgedAt = json['acknowledgedAt'] as String?;
    return TenantHouseRules(
      rules: [
        for (final r in (json['rules'] as List? ?? []))
          HouseRule.fromJson(r as Map<String, dynamic>),
      ],
      acknowledgedAt:
          acknowledgedAt == null ? null : DateTime.parse(acknowledgedAt),
    );
  }

  final List<HouseRule> rules;
  final DateTime? acknowledgedAt;

  bool get isAcknowledged => acknowledgedAt != null;
}

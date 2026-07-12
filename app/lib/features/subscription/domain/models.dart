import '../../../l10n/gen/app_localizations.dart';

/// Subscription tiers, ordered smallest → largest allowance (mirrors the
/// backend `Tier` enum and `tier-sizing.ts` ordering).
enum Tier {
  free,
  standard,
  pro;

  static Tier fromApi(String value) => switch (value) {
        'FREE' => Tier.free,
        'STANDARD' => Tier.standard,
        _ => Tier.pro,
      };

  String get api => switch (this) {
        Tier.free => 'FREE',
        Tier.standard => 'STANDARD',
        Tier.pro => 'PRO',
      };

  /// Display name. Takes [l10n] since this domain enum has no BuildContext
  /// of its own — callers pass `context.l10n`.
  String label(AppLocalizations l10n) => switch (this) {
        Tier.free => l10n.subscriptionTierFree,
        Tier.standard => l10n.subscriptionTierStandard,
        Tier.pro => l10n.subscriptionTierPro,
      };

  /// Monthly price (₱), per PHASE1.md. FREE is, well, free.
  String priceLabel(AppLocalizations l10n) => switch (this) {
        Tier.free => l10n.subscriptionPriceFree,
        Tier.standard => l10n.subscriptionPriceStandard,
        Tier.pro => l10n.subscriptionPricePro,
      };

  /// One-line summary of what the tier unlocks.
  String allowanceLabel(AppLocalizations l10n) => switch (this) {
        Tier.free => l10n.subscriptionAllowanceFree,
        Tier.standard => l10n.subscriptionAllowanceStandard,
        Tier.pro => l10n.subscriptionAllowancePro,
      };

  /// Strictly larger allowance than [other].
  bool isHigherThan(Tier other) => index > other.index;
}

class TierCaps {
  const TierCaps({required this.houseCap, required this.roomCap});

  factory TierCaps.fromJson(Map<String, dynamic> json) => TierCaps(
        houseCap: json['houseCap'] as int?,
        roomCap: json['roomCap'] as int?,
      );

  /// `null` means unlimited.
  final int? houseCap;
  final int? roomCap;
}

class RoomUsage {
  const RoomUsage({
    required this.id,
    required this.name,
    required this.locked,
    required this.occupied,
  });

  factory RoomUsage.fromJson(Map<String, dynamic> json) => RoomUsage(
        id: json['id'] as String,
        name: json['name'] as String,
        locked: json['locked'] as bool? ?? false,
        occupied: json['occupied'] as bool? ?? false,
      );

  final String id;
  final String name;
  final bool locked;
  final bool occupied;
}

class HouseUsage {
  const HouseUsage({
    required this.id,
    required this.name,
    required this.locked,
    required this.activeRooms,
    required this.occupied,
    required this.rooms,
  });

  factory HouseUsage.fromJson(Map<String, dynamic> json) => HouseUsage(
        id: json['id'] as String,
        name: json['name'] as String,
        locked: json['locked'] as bool? ?? false,
        activeRooms: (json['activeRooms'] ?? 0) as int,
        occupied: json['occupied'] as bool? ?? false,
        rooms: [
          for (final r in (json['rooms'] as List? ?? []))
            RoomUsage.fromJson(r as Map<String, dynamic>),
        ],
      );

  final String id;
  final String name;
  final bool locked;
  final int activeRooms;
  final bool occupied;
  final List<RoomUsage> rooms;
}

class SubscriptionUsage {
  const SubscriptionUsage({
    required this.activeHouses,
    required this.totalHouses,
    required this.houses,
  });

  factory SubscriptionUsage.fromJson(Map<String, dynamic> json) =>
      SubscriptionUsage(
        activeHouses: (json['activeHouses'] ?? 0) as int,
        totalHouses: (json['totalHouses'] ?? 0) as int,
        houses: [
          for (final h in (json['houses'] as List? ?? []))
            HouseUsage.fromJson(h as Map<String, dynamic>),
        ],
      );

  final int activeHouses;
  final int totalHouses;
  final List<HouseUsage> houses;
}

class Subscription {
  const Subscription({
    required this.tier,
    required this.caps,
    required this.usage,
    required this.overCap,
    this.tierPaidThru,
    this.cancelAtPeriodEnd = false,
    this.cancelsAt,
  });

  factory Subscription.fromJson(Map<String, dynamic> json) => Subscription(
        tier: Tier.fromApi(json['tier'] as String),
        tierPaidThru: json['tierPaidThru'] == null
            ? null
            : DateTime.parse(json['tierPaidThru'] as String),
        caps: TierCaps.fromJson(json['caps'] as Map<String, dynamic>),
        usage: SubscriptionUsage.fromJson(json['usage'] as Map<String, dynamic>),
        overCap: json['overCap'] as bool? ?? false,
        cancelAtPeriodEnd: json['cancelAtPeriodEnd'] as bool? ?? false,
        cancelsAt: json['cancelsAt'] == null
            ? null
            : DateTime.parse(json['cancelsAt'] as String),
      );

  final Tier tier;
  final DateTime? tierPaidThru;
  final TierCaps caps;
  final SubscriptionUsage usage;
  final bool overCap;
  /// True once the owner has requested cancel-at-period-end (POST /subscription/cancel).
  final bool cancelAtPeriodEnd;
  /// When the plan drops to Free — null means "at the next daily run" (no
  /// paid-through date on record).
  final DateTime? cancelsAt;

  /// Tiers a strict upgrade away from the current one (request targets).
  List<Tier> get upgradeOptions =>
      Tier.values.where((t) => t.isHigherThan(tier)).toList();

  /// Tiers a strict downgrade away from the current one (request targets).
  List<Tier> get downgradeOptions =>
      Tier.values.where((t) => tier.isHigherThan(t)).toList();
}

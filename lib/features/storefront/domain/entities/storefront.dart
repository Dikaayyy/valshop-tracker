const String unknownSkinDisplayName = 'Skin tidak dikenal';

class SkinTierInfo {
  const SkinTierInfo({
    required this.displayName,
    this.highlightColorHex,
    this.displayIcon,
    this.weaponName,
  });

  final String displayName;
  final String? highlightColorHex;
  final String? displayIcon;
  final String? weaponName;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'displayName': displayName,
        'highlightColorHex': highlightColorHex,
        'displayIcon': displayIcon,
        'weaponName': weaponName,
      };

  static SkinTierInfo? fromJsonOrNull(Object? raw) {
    if (raw is! Map<String, dynamic>) {
      return null;
    }
    final displayName = raw['displayName'];
    if (displayName is! String || displayName.trim().isEmpty) {
      return null;
    }
    final rawColor = raw['highlightColorHex'];
    final rawIcon = raw['displayIcon'];
    final rawWeapon = raw['weaponName'];
    return SkinTierInfo(
      displayName: displayName.trim(),
      highlightColorHex:
          rawColor is String && rawColor.trim().isNotEmpty
              ? rawColor.trim()
              : null,
      displayIcon:
          rawIcon is String && rawIcon.trim().isNotEmpty
              ? rawIcon.trim()
              : null,
      weaponName:
          rawWeapon is String && rawWeapon.trim().isNotEmpty
              ? rawWeapon.trim()
              : null,
    );
  }
}

class StoreSkinItem {
  const StoreSkinItem({
    required this.uuid,
    required this.displayName,
    this.displayIcon,
    this.priceVp,
    this.discountedPriceVp,
    this.discountPercent,
    this.tier,
    this.isSeen = true,
  });

  final String uuid;
  final String displayName;
  final String? displayIcon;
  final int? priceVp;
  final int? discountedPriceVp;
  final int? discountPercent;
  final SkinTierInfo? tier;
  final bool isSeen;
}

class NightMarket {
  const NightMarket({
    required this.offers,
    required this.remainingDurationInSeconds,
  });

  final List<StoreSkinItem> offers;
  final int remainingDurationInSeconds;
}

class Storefront {
  const Storefront({
    required this.dailyOffers,
    required this.dailyRemainingDurationInSeconds,
    required this.fetchedAt,
    this.nightMarket,
  });

  final List<StoreSkinItem> dailyOffers;
  final int dailyRemainingDurationInSeconds;
  final DateTime fetchedAt;
  final NightMarket? nightMarket;
}

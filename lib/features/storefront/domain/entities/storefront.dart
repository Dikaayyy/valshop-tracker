const String unknownSkinDisplayName = 'Skin tidak dikenal';

class StoreSkinItem {
  const StoreSkinItem({
    required this.uuid,
    required this.displayName,
    this.displayIcon,
  });

  final String uuid;
  final String displayName;
  final String? displayIcon;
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

class BonusStoreDto {
  const BonusStoreDto({
    required this.offerUuids,
    required this.remainingDurationInSeconds,
  });

  final List<String> offerUuids;
  final int remainingDurationInSeconds;

  static BonusStoreDto? fromJsonOrNull(Object? rawBonusStore) {
    if (rawBonusStore == null) {
      return null;
    }
    if (rawBonusStore is! Map<String, dynamic>) {
      throw const FormatException('Invalid BonusStore payload');
    }

    final rawOffers = rawBonusStore['BonusStoreOffers'];
    if (rawOffers == null) {
      return null;
    }
    if (rawOffers is! List) {
      throw const FormatException('Invalid BonusStoreOffers payload');
    }

    final uuids = <String>[];
    for (final entry in rawOffers) {
      if (entry is! Map<String, dynamic>) {
        continue;
      }
      final offer = entry['Offer'];
      if (offer is! Map<String, dynamic>) {
        continue;
      }

      String? itemId;
      final rewards = offer['Rewards'];
      if (rewards is List && rewards.isNotEmpty) {
        final firstReward = rewards.first;
        if (firstReward is Map<String, dynamic>) {
          final candidate = firstReward['ItemID'];
          if (candidate is String && candidate.trim().isNotEmpty) {
            itemId = candidate.trim();
          }
        }
      }

      if (itemId == null) {
        final fallbackOfferId = offer['OfferID'];
        if (fallbackOfferId is String && fallbackOfferId.trim().isNotEmpty) {
          itemId = fallbackOfferId.trim();
        }
      }

      if (itemId != null) {
        uuids.add(itemId);
      }
    }

    if (uuids.isEmpty) {
      return null;
    }

    final rawRemaining = rawBonusStore['BonusStoreRemainingDurationInSeconds'];
    final remainingSeconds = rawRemaining is num ? rawRemaining.toInt() : 0;

    return BonusStoreDto(
      offerUuids: List<String>.unmodifiable(uuids),
      remainingDurationInSeconds: remainingSeconds < 0 ? 0 : remainingSeconds,
    );
  }
}

class StorefrontDto {
  const StorefrontDto({
    required this.dailyOfferUuids,
    required this.dailyRemainingDurationInSeconds,
    this.bonusStore,
  });

  final List<String> dailyOfferUuids;
  final int dailyRemainingDurationInSeconds;
  final BonusStoreDto? bonusStore;

  factory StorefrontDto.fromJson(Map<String, dynamic> json) {
    final skinsPanel = json['SkinsPanelLayout'];
    if (skinsPanel is! Map<String, dynamic>) {
      throw const FormatException('Missing SkinsPanelLayout');
    }

    final rawSingleOffers = skinsPanel['SingleItemOffers'];
    if (rawSingleOffers is! List) {
      throw const FormatException('Missing SingleItemOffers');
    }

    final dailyUuids = rawSingleOffers
        .whereType<String>()
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toList(growable: false);

    final rawRemaining =
        skinsPanel['SingleItemOffersRemainingDurationInSeconds'];
    if (rawRemaining is! num) {
      throw const FormatException(
        'Missing SingleItemOffersRemainingDurationInSeconds',
      );
    }

    final remainingSeconds = rawRemaining.toInt();
    final bonusStore = BonusStoreDto.fromJsonOrNull(json['BonusStore']);

    return StorefrontDto(
      dailyOfferUuids: List<String>.unmodifiable(dailyUuids),
      dailyRemainingDurationInSeconds:
          remainingSeconds < 0 ? 0 : remainingSeconds,
      bonusStore: bonusStore,
    );
  }
}

import '../../../../core/constants/riot_constants.dart';

int? _extractVpCost(Object? rawCostMap) {
  if (rawCostMap is! Map) {
    return null;
  }
  for (final entry in rawCostMap.entries) {
    final key = entry.key;
    if (key is String &&
        key.toLowerCase() == RiotConstants.valorantPointsCurrencyId) {
      final value = entry.value;
      if (value is num) {
        final cost = value.toInt();
        return cost >= 0 ? cost : null;
      }
    }
  }
  return null;
}

String? _extractRewardItemUuid(Map<String, dynamic> offer) {
  final rewards = offer['Rewards'];
  if (rewards is List && rewards.isNotEmpty) {
    final firstReward = rewards.first;
    if (firstReward is Map<String, dynamic>) {
      final candidate = firstReward['ItemID'];
      if (candidate is String && candidate.trim().isNotEmpty) {
        return candidate.trim();
      }
    }
  }
  return null;
}

String? _extractOfferItemUuid(Map<String, dynamic> offer) {
  final rewardItemId = _extractRewardItemUuid(offer);
  if (rewardItemId != null) {
    return rewardItemId;
  }

  final fallbackOfferId = offer['OfferID'];
  if (fallbackOfferId is String && fallbackOfferId.trim().isNotEmpty) {
    return fallbackOfferId.trim();
  }
  return null;
}

class BonusStoreOfferDto {
  const BonusStoreOfferDto({
    required this.uuid,
    this.priceVp,
    this.discountedPriceVp,
    this.discountPercent,
    this.isSeen = false,
  });

  final String uuid;
  final int? priceVp;
  final int? discountedPriceVp;
  final int? discountPercent;
  final bool isSeen;
}

class BonusStoreDto {
  const BonusStoreDto({
    required this.offerUuids,
    required this.remainingDurationInSeconds,
    this.offerDetails = const <BonusStoreOfferDto>[],
  });

  final List<String> offerUuids;
  final List<BonusStoreOfferDto> offerDetails;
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
    final details = <BonusStoreOfferDto>[];
    for (final entry in rawOffers) {
      if (entry is! Map<String, dynamic>) {
        continue;
      }
      final offer = entry['Offer'];
      if (offer is! Map<String, dynamic>) {
        continue;
      }

      final itemId = _extractOfferItemUuid(offer);
      if (itemId == null) {
        continue;
      }

      final priceVp = _extractVpCost(offer['Cost']);
      final discountedPriceVp = _extractVpCost(entry['DiscountCosts']);
      final rawDiscount = entry['DiscountPercent'];
      final discountPercent = rawDiscount is num ? rawDiscount.toInt() : null;
      final isSeen = entry['IsSeen'] == true;

      uuids.add(itemId);
      details.add(
        BonusStoreOfferDto(
          uuid: itemId,
          priceVp: priceVp,
          discountedPriceVp: discountedPriceVp,
          discountPercent:
              discountPercent != null && discountPercent > 0
                  ? discountPercent
                  : null,
          isSeen: isSeen,
        ),
      );
    }

    if (uuids.isEmpty) {
      return null;
    }

    final rawRemaining = rawBonusStore['BonusStoreRemainingDurationInSeconds'];
    final remainingSeconds = rawRemaining is num ? rawRemaining.toInt() : 0;

    return BonusStoreDto(
      offerUuids: List<String>.unmodifiable(uuids),
      offerDetails: List<BonusStoreOfferDto>.unmodifiable(details),
      remainingDurationInSeconds: remainingSeconds < 0 ? 0 : remainingSeconds,
    );
  }
}

class StorefrontDto {
  const StorefrontDto({
    required this.dailyOfferUuids,
    required this.dailyRemainingDurationInSeconds,
    this.dailyOfferPricesVp = const <String, int>{},
    this.bonusStore,
  });

  final List<String> dailyOfferUuids;
  final Map<String, int> dailyOfferPricesVp;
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

    final dailyPrices = <String, int>{};
    final rawStoreOffers = skinsPanel['SingleItemStoreOffers'];
    if (rawStoreOffers is List) {
      for (final rawOffer in rawStoreOffers) {
        if (rawOffer is! Map<String, dynamic>) {
          continue;
        }
        final cost = _extractVpCost(rawOffer['Cost']);
        if (cost == null) {
          continue;
        }
        final rewardItemId = _extractRewardItemUuid(rawOffer);
        if (rewardItemId != null) {
          dailyPrices[rewardItemId.toLowerCase()] = cost;
        }
        final offerId = rawOffer['OfferID'];
        if (offerId is String && offerId.trim().isNotEmpty) {
          dailyPrices[offerId.trim().toLowerCase()] = cost;
        }
      }
    }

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
      dailyOfferPricesVp: Map<String, int>.unmodifiable(dailyPrices),
      dailyRemainingDurationInSeconds:
          remainingSeconds < 0 ? 0 : remainingSeconds,
      bonusStore: bonusStore,
    );
  }
}

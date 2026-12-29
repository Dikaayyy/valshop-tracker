import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';

import '../../../../core/constants/riot_constants.dart';
import '../../domain/entities/storefront.dart';
import '../models/skin_level_dto.dart';

class ValorantApiDataSource {
  ValorantApiDataSource({
    required this._dio,
    Future<Directory> Function()? getSupportDirectory,
  }) : _getSupportDirectory =
            getSupportDirectory ?? getApplicationSupportDirectory;

  final Dio _dio;
  final Future<Directory> Function() _getSupportDirectory;

  Future<String> fetchRiotClientVersion() async {
    final response = await _dio.get<Object?>(RiotConstants.valorantVersionUrl);
    final payload = response.data;
    if (payload is! Map<String, dynamic>) {
      throw const FormatException('Invalid version response');
    }

    final data = payload['data'];
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Missing version data');
    }

    final version = data['riotClientVersion'];
    if (version is! String || version.trim().isEmpty) {
      throw const FormatException('Missing riotClientVersion');
    }

    return version.trim();
  }

  Future<Map<String, SkinLevelDto>> getSkinCatalog(
    String riotClientVersion,
  ) async {
    final cached = await _tryReadCachedCatalog(riotClientVersion);
    if (cached != null) {
      return cached;
    }

    final fetchedList = await _fetchSkinLevelsFromApi();
    await _tryWriteCache(
      riotClientVersion: riotClientVersion,
      skins: fetchedList,
    );

    return _indexByLowercaseUuid(fetchedList);
  }

  /// Best-effort enrichment mapping lowercase skin-level UUID -> Content Tier.
  /// Never throws so missing tier metadata cannot break storefront rendering.
  Future<Map<String, SkinTierInfo>> getSkinTierMap(
    String riotClientVersion,
  ) async {
    final cached = await _tryReadCachedTierMap(riotClientVersion);
    if (cached != null) {
      return cached;
    }

    try {
      final results = await Future.wait<Response<Object?>>(<Future<Response<Object?>>>[
        _dio.get<Object?>(RiotConstants.valorantContentTiersUrl),
        _dio.get<Object?>(RiotConstants.valorantWeaponsUrl),
      ]);

      final tiersByUuid = _parseContentTiers(results[0].data);
      final tierByLevelUuid = _parseWeaponSkinTierMap(
        results[1].data,
        tiersByUuid,
      );

      if (tierByLevelUuid.isNotEmpty) {
        await _tryWriteTierCache(
          riotClientVersion: riotClientVersion,
          tierMap: tierByLevelUuid,
        );
      }

      return tierByLevelUuid;
    } on Object {
      return const <String, SkinTierInfo>{};
    }
  }

  Map<String, SkinTierInfo> _parseContentTiers(Object? payload) {
    if (payload is! Map<String, dynamic>) {
      return const <String, SkinTierInfo>{};
    }
    final rawList = payload['data'];
    if (rawList is! List) {
      return const <String, SkinTierInfo>{};
    }

    final tiers = <String, SkinTierInfo>{};
    for (final item in rawList) {
      if (item is! Map<String, dynamic>) {
        continue;
      }
      final uuid = item['uuid'];
      final displayName = item['displayName'];
      if (uuid is! String ||
          uuid.trim().isEmpty ||
          displayName is! String ||
          displayName.trim().isEmpty) {
        continue;
      }

      final rawColor = item['highlightColor'];
      String? hex;
      if (rawColor is String) {
        final cleaned = rawColor.trim().replaceFirst('#', '');
        if (cleaned.length >= 6) {
          hex = '#${cleaned.substring(0, 6).toUpperCase()}';
        }
      }

      final rawIcon = item['displayIcon'];
      final icon =
          rawIcon is String && rawIcon.trim().isNotEmpty ? rawIcon.trim() : null;

      tiers[uuid.trim().toLowerCase()] = SkinTierInfo(
        displayName: displayName.trim(),
        highlightColorHex: hex,
        displayIcon: icon,
      );
    }

    return tiers;
  }

  Map<String, SkinTierInfo> _parseWeaponSkinTierMap(
    Object? payload,
    Map<String, SkinTierInfo> tiersByUuid,
  ) {
    if (payload is! Map<String, dynamic> || tiersByUuid.isEmpty) {
      return const <String, SkinTierInfo>{};
    }
    final rawWeapons = payload['data'];
    if (rawWeapons is! List) {
      return const <String, SkinTierInfo>{};
    }

    final map = <String, SkinTierInfo>{};
    for (final weapon in rawWeapons) {
      if (weapon is! Map<String, dynamic>) {
        continue;
      }
      final rawWeaponName = weapon['displayName'];
      final weaponName =
          rawWeaponName is String && rawWeaponName.trim().isNotEmpty
              ? rawWeaponName.trim()
              : null;
      final skins = weapon['skins'];
      if (skins is! List) {
        continue;
      }
      for (final skin in skins) {
        if (skin is! Map<String, dynamic>) {
          continue;
        }
        final tierUuid = skin['contentTierUuid'];
        if (tierUuid is! String || tierUuid.trim().isEmpty) {
          continue;
        }
        final baseTier = tiersByUuid[tierUuid.trim().toLowerCase()];
        if (baseTier == null) {
          continue;
        }
        final enrichedTier = SkinTierInfo(
          displayName: baseTier.displayName,
          highlightColorHex: baseTier.highlightColorHex,
          displayIcon: baseTier.displayIcon,
          weaponName: weaponName,
        );
        final levels = skin['levels'];
        if (levels is! List) {
          continue;
        }
        for (final level in levels) {
          if (level is! Map<String, dynamic>) {
            continue;
          }
          final levelUuid = level['uuid'];
          if (levelUuid is String && levelUuid.trim().isNotEmpty) {
            map[levelUuid.trim().toLowerCase()] = enrichedTier;
          }
        }
      }
    }

    return map;
  }

  Future<List<SkinLevelDto>> _fetchSkinLevelsFromApi() async {
    final response = await _dio.get<Object?>(
      RiotConstants.valorantSkinLevelsUrl,
    );
    final payload = response.data;
    if (payload is! Map<String, dynamic>) {
      throw const FormatException('Invalid skinlevels response');
    }

    final rawList = payload['data'];
    if (rawList is! List) {
      throw const FormatException('Missing skinlevels data');
    }

    final skins = <SkinLevelDto>[];
    for (final item in rawList) {
      if (item is! Map<String, dynamic>) {
        continue;
      }
      try {
        skins.add(SkinLevelDto.fromJson(item));
      } on FormatException {
        continue;
      }
    }

    return skins;
  }

  Future<File> _cacheFile(String fileName) async {
    final dir = await _getSupportDirectory();
    return File('${dir.path}${Platform.pathSeparator}$fileName');
  }

  Future<Map<String, SkinLevelDto>?> _tryReadCachedCatalog(
    String expectedVersion,
  ) async {
    try {
      final file = await _cacheFile(RiotConstants.skinLevelsCacheFileName);
      if (!await file.exists()) {
        return null;
      }

      final rawContent = await file.readAsString();
      final decoded = jsonDecode(rawContent);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }

      final cachedVersion = decoded['riotClientVersion'];
      if (cachedVersion is! String || cachedVersion != expectedVersion) {
        return null;
      }

      final rawSkins = decoded['data'];
      if (rawSkins is! List || rawSkins.isEmpty) {
        return null;
      }

      final skins = <SkinLevelDto>[];
      for (final item in rawSkins) {
        if (item is! Map<String, dynamic>) {
          return null;
        }
        skins.add(SkinLevelDto.fromJson(item));
      }

      return _indexByLowercaseUuid(skins);
    } on Object {
      return null;
    }
  }

  Future<void> _tryWriteCache({
    required String riotClientVersion,
    required List<SkinLevelDto> skins,
  }) async {
    try {
      final file = await _cacheFile(RiotConstants.skinLevelsCacheFileName);
      await file.parent.create(recursive: true);
      final encoded = jsonEncode(<String, dynamic>{
        'riotClientVersion': riotClientVersion,
        'data': skins.map((skin) => skin.toJson()).toList(growable: false),
      });
      await file.writeAsString(encoded, flush: true);
    } on Object {
      // Cache write failure is non-fatal; live data is already in memory.
    }
  }

  Future<Map<String, SkinTierInfo>?> _tryReadCachedTierMap(
    String expectedVersion,
  ) async {
    try {
      final file = await _cacheFile(RiotConstants.skinTiersCacheFileName);
      if (!await file.exists()) {
        return null;
      }
      final rawContent = await file.readAsString();
      final decoded = jsonDecode(rawContent);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }
      final cachedVersion = decoded['riotClientVersion'];
      if (cachedVersion is! String || cachedVersion != expectedVersion) {
        return null;
      }
      final rawData = decoded['data'];
      if (rawData is! Map<String, dynamic> || rawData.isEmpty) {
        return null;
      }
      final result = <String, SkinTierInfo>{};
      for (final entry in rawData.entries) {
        final info = SkinTierInfo.fromJsonOrNull(entry.value);
        if (info != null) {
          result[entry.key.toLowerCase()] = info;
        }
      }
      return result.isEmpty ? null : result;
    } on Object {
      return null;
    }
  }

  Future<void> _tryWriteTierCache({
    required String riotClientVersion,
    required Map<String, SkinTierInfo> tierMap,
  }) async {
    try {
      final file = await _cacheFile(RiotConstants.skinTiersCacheFileName);
      await file.parent.create(recursive: true);
      final encoded = jsonEncode(<String, dynamic>{
        'riotClientVersion': riotClientVersion,
        'data': tierMap.map((key, value) => MapEntry(key, value.toJson())),
      });
      await file.writeAsString(encoded, flush: true);
    } on Object {
      // Non-fatal enrichment cache.
    }
  }

  Map<String, SkinLevelDto> _indexByLowercaseUuid(List<SkinLevelDto> skins) {
    final map = <String, SkinLevelDto>{};
    for (final skin in skins) {
      map[skin.uuid.toLowerCase()] = skin;
    }
    return map;
  }
}

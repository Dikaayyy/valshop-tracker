import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';

import '../../../../core/constants/riot_constants.dart';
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

  Future<File> _cacheFile() async {
    final dir = await _getSupportDirectory();
    return File(
      '${dir.path}${Platform.pathSeparator}${RiotConstants.skinLevelsCacheFileName}',
    );
  }

  Future<Map<String, SkinLevelDto>?> _tryReadCachedCatalog(
    String expectedVersion,
  ) async {
    try {
      final file = await _cacheFile();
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
      final file = await _cacheFile();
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

  Map<String, SkinLevelDto> _indexByLowercaseUuid(List<SkinLevelDto> skins) {
    final map = <String, SkinLevelDto>{};
    for (final skin in skins) {
      map[skin.uuid.toLowerCase()] = skin;
    }
    return map;
  }
}

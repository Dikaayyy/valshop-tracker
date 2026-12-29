import 'dart:convert';

import 'package:dio/dio.dart';

import '../../../../core/constants/riot_constants.dart';
import '../models/storefront_dto.dart';

class RiotStoreRemoteDataSource {
  RiotStoreRemoteDataSource({required this._dio});

  final Dio _dio;

  static String encodeClientPlatform() {
    return base64Encode(utf8.encode(RiotConstants.clientPlatformJson));
  }

  static Map<String, String> buildStorefrontHeaders({
    required String accessToken,
    required String entitlementsToken,
    required String riotClientVersion,
  }) {
    return <String, String>{
      RiotConstants.headerAuthorization: 'Bearer $accessToken',
      RiotConstants.headerEntitlementsJwt: entitlementsToken,
      RiotConstants.headerClientVersion: riotClientVersion,
      RiotConstants.headerClientPlatform: encodeClientPlatform(),
      RiotConstants.headerContentType: RiotConstants.contentTypeJson,
    };
  }

  Future<String> fetchEntitlementsToken(String accessToken) async {
    final response = await _dio.post<Object?>(
      RiotConstants.entitlementsUrl,
      data: const <String, dynamic>{},
      options: Options(
        headers: <String, String>{
          RiotConstants.headerAuthorization: 'Bearer $accessToken',
          RiotConstants.headerContentType: RiotConstants.contentTypeJson,
        },
        followRedirects: false,
        preserveHeaderCase: true,
      ),
    );

    final data = response.data;
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Invalid entitlements response');
    }

    final token = data['entitlements_token'];
    if (token is! String || token.trim().isEmpty) {
      throw const FormatException('Missing entitlements_token');
    }

    return token.trim();
  }

  Future<String> fetchPuuid(String accessToken) async {
    final response = await _dio.get<Object?>(
      RiotConstants.userInfoUrl,
      options: Options(
        headers: <String, String>{
          RiotConstants.headerAuthorization: 'Bearer $accessToken',
        },
        followRedirects: false,
        preserveHeaderCase: true,
      ),
    );

    final data = response.data;
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Invalid userinfo response');
    }

    final sub = data['sub'];
    if (sub is! String || sub.trim().isEmpty) {
      throw const FormatException('Missing sub in userinfo');
    }

    return sub.trim();
  }

  Future<StorefrontDto> fetchStorefront({
    required String puuid,
    required String accessToken,
    required String entitlementsToken,
    required String riotClientVersion,
  }) async {
    final response = await _dio.post<Object?>(
      RiotConstants.storefrontUrl(puuid),
      data: const <String, dynamic>{},
      options: Options(
        headers: buildStorefrontHeaders(
          accessToken: accessToken,
          entitlementsToken: entitlementsToken,
          riotClientVersion: riotClientVersion,
        ),
        followRedirects: false,
        preserveHeaderCase: true,
      ),
    );

    final data = response.data;
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Invalid storefront response');
    }

    return StorefrontDto.fromJson(data);
  }
}

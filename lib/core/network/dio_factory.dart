import 'package:dio/dio.dart';

import '../constants/riot_constants.dart';

abstract final class DioFactory {
  static const Duration _connectTimeout = Duration(seconds: 15);
  static const Duration _sendTimeout = Duration(seconds: 15);
  static const Duration _receiveTimeout = Duration(seconds: 20);

  static Dio createRiotDio() {
    return Dio(
      BaseOptions(
        connectTimeout: _connectTimeout,
        sendTimeout: _sendTimeout,
        receiveTimeout: _receiveTimeout,
        preserveHeaderCase: true,
        followRedirects: false,
        responseType: ResponseType.json,
      ),
    );
  }

  static Dio createValorantApiDio() {
    return Dio(
      BaseOptions(
        baseUrl: RiotConstants.valorantApiBaseUrl,
        connectTimeout: _connectTimeout,
        sendTimeout: _sendTimeout,
        receiveTimeout: _receiveTimeout,
        followRedirects: true,
        responseType: ResponseType.json,
      ),
    );
  }
}

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../constants/riot_constants.dart';

class SecureTokenStorage {
  SecureTokenStorage({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(),
            );

  final FlutterSecureStorage _storage;

  Future<String?> readAccessToken() {
    return _storage.read(key: RiotConstants.storageKeyAccessToken);
  }

  Future<void> writeAccessToken(String token) {
    return _storage.write(
      key: RiotConstants.storageKeyAccessToken,
      value: token,
    );
  }

  Future<String?> readEntitlementsToken() {
    return _storage.read(key: RiotConstants.storageKeyEntitlementsToken);
  }

  Future<void> writeEntitlementsToken(String token) {
    return _storage.write(
      key: RiotConstants.storageKeyEntitlementsToken,
      value: token,
    );
  }

  Future<String?> readPuuid() {
    return _storage.read(key: RiotConstants.storageKeyPuuid);
  }

  Future<void> writePuuid(String puuid) {
    return _storage.write(
      key: RiotConstants.storageKeyPuuid,
      value: puuid,
    );
  }

  Future<void> deleteAll() {
    return _storage.deleteAll();
  }
}

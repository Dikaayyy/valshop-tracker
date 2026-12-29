import '../../../core/storage/secure_token_storage.dart';
import '../../../core/storage/session_wiper.dart';
import '../domain/auth_repository.dart';

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl({
    required this._secureStorage,
    required this._sessionWiper,
  });

  final SecureTokenStorage _secureStorage;
  final SessionWiper _sessionWiper;

  @override
  Future<bool> hasActiveSession() async {
    final token = await _secureStorage.readAccessToken();
    return token != null && token.isNotEmpty;
  }

  @override
  Future<String?> getAccessToken() {
    return _secureStorage.readAccessToken();
  }

  @override
  Future<void> saveAccessToken(String accessToken) {
    return _secureStorage.writeAccessToken(accessToken);
  }

  @override
  Future<void> logout() {
    return _sessionWiper.wipeSession();
  }
}

abstract interface class AuthRepository {
  Future<bool> hasActiveSession();

  Future<String?> getAccessToken();

  Future<void> saveAccessToken(String accessToken);

  Future<void> logout();
}

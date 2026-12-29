import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/secure_token_storage.dart';
import '../../../core/storage/session_wiper.dart';
import '../data/auth_repository_impl.dart';
import '../domain/auth_repository.dart';

enum AuthStatus {
  unauthenticated,
  authenticated,
  sessionExpired,
}

final secureTokenStorageProvider = Provider<SecureTokenStorage>((ref) {
  return SecureTokenStorage();
});

final sessionWiperProvider = Provider<SessionWiper>((ref) {
  return SessionWiper(
    secureStorage: ref.watch(secureTokenStorageProvider),
  );
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepositoryImpl(
    secureStorage: ref.watch(secureTokenStorageProvider),
    sessionWiper: ref.watch(sessionWiperProvider),
  );
});

class AuthController extends AsyncNotifier<AuthStatus> {
  @override
  Future<AuthStatus> build() async {
    final hasSession = await ref.watch(authRepositoryProvider).hasActiveSession();
    return hasSession ? AuthStatus.authenticated : AuthStatus.unauthenticated;
  }

  Future<void> completeLogin(String accessToken) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      await ref.read(authRepositoryProvider).saveAccessToken(accessToken);
      return AuthStatus.authenticated;
    });
  }

  Future<void> logout() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      await ref.read(authRepositoryProvider).logout();
      return AuthStatus.unauthenticated;
    });
  }

  void markSessionExpired() {
    state = const AsyncData(AuthStatus.sessionExpired);
  }
}

final authControllerProvider =
    AsyncNotifierProvider<AuthController, AuthStatus>(AuthController.new);

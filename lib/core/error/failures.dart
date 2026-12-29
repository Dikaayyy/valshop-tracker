enum StorefrontFailureStage {
  version('version'),
  entitlements('entitlements'),
  userinfo('userinfo'),
  storefront('storefront'),
  catalog('katalog');

  const StorefrontFailureStage(this.label);

  final String label;
}

sealed class AppFailure implements Exception {
  const AppFailure(
    this.message, {
    this.stage,
    this.statusCode,
    this.errorCode,
  });

  final String message;
  final StorefrontFailureStage? stage;
  final int? statusCode;
  final String? errorCode;

  String get failureType;

  @override
  String toString() => message;
}

final class SessionExpiredFailure extends AppFailure {
  const SessionExpiredFailure([
    super.message = 'Sesi berakhir. Silakan login ulang.',
    StorefrontFailureStage? stage,
    int? statusCode,
    String? errorCode,
  ]) : super(
          stage: stage,
          statusCode: statusCode,
          errorCode: errorCode,
        );

  @override
  String get failureType => 'SessionExpiredFailure';
}

final class NetworkFailure extends AppFailure {
  const NetworkFailure([
    super.message = 'Gangguan jaringan. Periksa koneksi internet Anda.',
    StorefrontFailureStage? stage,
  ]) : super(stage: stage);

  @override
  String get failureType => 'NetworkFailure';
}

final class ServerFailure extends AppFailure {
  const ServerFailure({
    super.stage,
    super.statusCode,
    super.errorCode,
    String message = 'Server sedang bermasalah. Coba lagi beberapa saat.',
  }) : super(message);

  @override
  String get failureType => 'ServerFailure';
}

final class DataParsingFailure extends AppFailure {
  const DataParsingFailure([
    super.message = 'Gagal memproses data toko.',
    StorefrontFailureStage? stage,
  ]) : super(stage: stage);

  @override
  String get failureType => 'DataParsingFailure';
}

final class RequestCancelledFailure extends AppFailure {
  const RequestCancelledFailure() : super('Permintaan dibatalkan.');

  @override
  String get failureType => 'RequestCancelledFailure';
}

final class UnexpectedFailure extends AppFailure {
  const UnexpectedFailure([
    super.message = 'Terjadi kesalahan tak terduga.',
    StorefrontFailureStage? stage,
  ]) : super(stage: stage);

  @override
  String get failureType => 'UnexpectedFailure';
}

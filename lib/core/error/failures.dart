sealed class AppFailure implements Exception {
  const AppFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

final class SessionExpiredFailure extends AppFailure {
  const SessionExpiredFailure([
    super.message = 'Sesi berakhir. Silakan login ulang.',
  ]);
}

final class NetworkFailure extends AppFailure {
  const NetworkFailure([
    super.message = 'Gangguan jaringan. Periksa koneksi internet Anda.',
  ]);
}

final class ServerFailure extends AppFailure {
  const ServerFailure({
    this.statusCode,
    String message = 'Server sedang bermasalah. Coba lagi beberapa saat.',
  }) : super(message);

  final int? statusCode;
}

final class DataParsingFailure extends AppFailure {
  const DataParsingFailure([
    super.message = 'Gagal memproses data toko.',
  ]);
}

final class UnexpectedFailure extends AppFailure {
  const UnexpectedFailure([
    super.message = 'Terjadi kesalahan tak terduga.',
  ]);
}

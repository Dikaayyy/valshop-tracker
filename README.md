# Valorant Store Tracker

Aplikasi pribadi Android berbasis Flutter (100% client-side, tanpa backend, proxy, atau layanan perantara) untuk melihat **Daily Store** (4 skin) dan **Night Market** (6 skin, hanya tampil saat event aktif).

> **Disclaimer**: Aplikasi ini menggunakan API tidak resmi (*unofficial API*) dan **tidak berafiliasi dengan, didukung oleh, atau disponsori oleh Riot Games**. Valorant dan Riot Games adalah merek dagang milik Riot Games, Inc.

## Cara Menjalankan dan Build

Prasyarat: Flutter SDK (Android toolchain, Android SDK API 24+).

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

### Build APK Release

```bash
flutter build apk --release
```

- **Lokasi APK release**: `build/app/outputs/flutter-apk/app-release.apk`
- **Catatan signing**: Konfigurasi `release` di `android/app/build.gradle.kts` saat ini masih menggunakan **debug key** bawaan (`signingConfig = signingConfigs.getByName("debug")`). Ini sudah cukup untuk instalasi dan pemakaian pribadi di perangkat sendiri, namun tidak untuk distribusi ke Play Store.
- **Catatan `kotlin.incremental=false`**: Di `android/gradle.properties`, flag `kotlin.incremental=false` ditambahkan sebagai workaround bug Kotlin incremental compiler di Windows saat Pub Cache (mis. drive `C:`) dan direktori proyek (mis. drive `D:`) berada di drive yang berbeda (`this and base files have different roots`). Flag ini hanya memengaruhi proses kompilasi Gradle dan tidak mengubah perilaku runtime aplikasi.

## Alur Data

1. **Login via Embedded WebView**: Pengguna masuk ke halaman autentikasi Riot (`https://auth.riotgames.com/authorize?...`). Redirect ke `https://playvalorant.com/opt_in` dicegat, `access_token` diambil dari **URL fragment** (bukan query), halaman tujuan tidak dimuat, dan WebView langsung ditutup.
2. **3 Request Paralel (`Future.wait`)**:
   - `POST https://entitlements.auth.riotgames.com/api/token/v1` → mengambil `entitlements_token`.
   - `GET https://auth.riotgames.com/userinfo` → mengambil `sub` (PUUID).
   - `GET https://valorant-api.com/v1/version` → mengambil `data.riotClientVersion`.
3. **Storefront**: `POST https://pd.ap.a.pvp.net/store/v3/storefront/<puuid>` dengan body `{}` dan header wajib berkapitalisasi persis (`Authorization`, `X-Riot-Entitlements-JWT`, `X-Riot-ClientVersion`, `X-Riot-ClientPlatform`, `Content-Type`) untuk membaca Daily Store dan Night Market (opsional/nullable).
4. **Katalog Skin & Cache Lokal**: `GET https://valorant-api.com/v1/weapons/skinlevels` disimpan di application support directory sebagai `skinlevels_cache.json` bersama `riotClientVersion`. Katalog hanya diunduh ulang jika versi berubah, file belum ada, atau file rusak.

## Catatan Keamanan

- **Penyimpanan aman**: `access_token`, `entitlements_token`, dan `puuid` hanya disimpan di `flutter_secure_storage` (Android Keystore). Tidak memakai `SharedPreferences`, SQLite, atau file JSON untuk token/cookie.
- **Penghapusan sesi tunggal (`SessionWiper`)**: Menghapus seluruh data `flutter_secure_storage` dan cookie WebView (`try/finally`) saat Logout, HTTP 401/403 dari host Riot (`auth.riotgames.com`, `entitlements.auth.riotgames.com`, `pd.ap.a.pvp.net`), atau HTTP 400 dengan `errorCode` `"BAD_CLAIMS"` dari `pd`. Error dari `valorant-api.com`, gangguan jaringan, timeout, dan 5xx tidak menghapus sesi.
- **Isolasi jaringan & HTTPS saja**: Dua instance `Dio` terpisah (token tidak pernah terkirim ke `valorant-api.com`), `preserveHeaderCase: true` dan `followRedirects: false` pada Dio Riot, verifikasi sertifikat TLS tetap aktif, serta `android:allowBackup="false"` dan `android:usesCleartextTraffic="false"` di `AndroidManifest.xml`.
- **Pembatasan WebView**: Allowlist main frame ketat (`https` + pencocokan host persis ke `auth.riotgames.com`, `authenticate.riotgames.com`, `playvalorant.com`), sub-frame hanya `https`, file access dimatikan (`setAllowFileAccess(false)`), dan tanpa eksekusi/channel JavaScript dari kode Dart.
- **Zero logging & error aman**: Tidak ada `LogInterceptor`, `print`, `debugPrint`, `log`, atau layanan analytics/crash reporting. Pesan error tidak memuat token, PUUID, header, body, atau URL; informasi diagnostik tambahan hanya tampil di build debug (`kDebugMode`).

## Keterbatasan

- **Sesi pendek**: `access_token` Riot berlaku sekitar ~1 jam tanpa refresh otomatis; saat kedaluwarsa aplikasi akan membersihkan sesi dan meminta login ulang.
- **Region tetap `ap`**: Endpoint storefront diarahkan ke shard Asia-Pacific (`pd.ap.a.pvp.net`).
- **Login sosial diblokir**: Login lewat Google, Apple, Facebook, atau penyedia pihak ketiga lainnya diblokir oleh allowlist WebView. Pengguna harus login memakai username dan password akun Riot langsung.

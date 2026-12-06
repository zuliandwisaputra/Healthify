/// Konstanta global aplikasi Healthify.
abstract final class AppConstants {
  static const appName = 'Healthify';

  /// Base URL Laravel API.
  ///
  /// Default `10.0.2.2` = alamat laptop dilihat dari emulator Android.
  /// Untuk HP fisik, jalankan dengan IP laptop di Wi-Fi yang sama:
  /// `flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8000/api`
  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000/api',
  );

  static const connectTimeout = Duration(seconds: 10);
  static const receiveTimeout = Duration(seconds: 15);
}

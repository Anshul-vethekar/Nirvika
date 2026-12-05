/// Build-time configuration resolved from `--dart-define` values.
///
/// Nothing here is a secret in the client sense, but we never hard-code a real key:
/// an unconfigured value is surfaced to the UI rather than silently "working".
class AppConfig {
  const AppConfig._();

  /// Base URL of the NIRVIKA backend. Default targets the Android emulator loopback
  /// (10.0.2.2 maps to host localhost).
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8080',
  );

  /// Google Maps Android API key. Empty when not supplied at build time.
  static const String googleMapsApiKey = String.fromEnvironment(
    'GOOGLE_MAPS_API_KEY',
    defaultValue: '',
  );

  /// True only when a non-blank maps key was provided at build time.
  static bool get isMapsConfigured => googleMapsApiKey.trim().isNotEmpty;

  /// WebSocket (STOMP) base derived from [apiBaseUrl] with an http->ws scheme swap.
  static String get wsBaseUrl {
    final uri = Uri.parse(apiBaseUrl);
    final scheme = uri.scheme == 'https' ? 'wss' : 'ws';
    return uri.replace(scheme: scheme).toString();
  }

  static const Duration connectTimeout = Duration(seconds: 12);
  static const Duration receiveTimeout = Duration(seconds: 20);
}

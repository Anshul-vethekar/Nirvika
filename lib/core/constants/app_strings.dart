/// User-facing strings. English is the baseline locale; the structure is ready for
/// translation but no fake localisations are shipped.
abstract final class AppStrings {
  const AppStrings._();

  static const String appName = 'NIRVIKA';
  static const String tagline = 'Safety, risk-aware and always by your side';

  // Auth
  static const String welcome = 'Welcome';
  static const String login = 'Sign in';
  static const String register = 'Create account';
  static const String logout = 'Sign out';
  static const String phoneNumber = 'Mobile number';
  static const String password = 'Password';
  static const String fullName = 'Full name';
  static const String emailOptional = 'Email (optional)';
  static const String forgotPassword = 'Forgot password?';

  // Honesty / status
  static const String protected = 'Protected';
  static const String notProtected = 'Not protected';
  static const String degraded = 'Degraded';

  // Errors
  static const String backendUnreachable =
      'Backend unreachable. Check your connection or the server address.';
  static const String offlineCached = 'Offline — showing cached data';
  static const String mapsNotConfigured =
      'Google Maps is not configured. Add GOOGLE_MAPS_API_KEY to enable the map.';
}

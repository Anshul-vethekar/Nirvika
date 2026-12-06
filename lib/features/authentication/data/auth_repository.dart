import '../../../core/models/user.dart';
import '../../../core/network/api_client.dart';

/// Talks to `/api/v1/auth` and `/api/v1/users/me`. Persists tokens via the client's
/// [TokenStore] so a successful login survives an app restart.
class AuthRepository {
  AuthRepository(this._api);

  final ApiClient _api;

  Future<TokenResponse> register({
    required String fullName,
    required String phone,
    String? email,
    required String password,
    required String otp,
  }) async {
    final data = await _api.post('/auth/register', data: {
      'fullName': fullName,
      'phone': phone,
      'email': (email == null || email.trim().isEmpty) ? null : email.trim(),
      'password': password,
      'otp': otp,
    }) as Map<String, dynamic>;
    final tokens = TokenResponse.fromJson(data);
    await _persist(tokens);
    return tokens;
  }

  /// Requests a verification code for a new account. Throws if the number is taken.
  /// The code is delivered to [email].
  Future<OtpResponse> requestRegistrationOtp(String phone, String email) async {
    final data = await _api.post('/auth/register/otp', data: {
      'phone': phone,
      'email': email.trim(),
    }) as Map<String, dynamic>;
    return OtpResponse.fromJson(data);
  }

  /// Requests a password-reset code. Throws if no account uses this number.
  Future<OtpResponse> requestPasswordResetOtp(String phone) async {
    final data = await _api.post('/auth/password/otp', data: {'phone': phone})
        as Map<String, dynamic>;
    return OtpResponse.fromJson(data);
  }

  /// Completes a password reset with the code sent to [phone].
  Future<void> resetPassword({
    required String phone,
    required String otp,
    required String newPassword,
  }) async {
    await _api.post('/auth/password/reset', data: {
      'phone': phone,
      'otp': otp,
      'newPassword': newPassword,
    });
  }

  Future<TokenResponse> login({required String phone, required String password}) async {
    final data = await _api.post('/auth/login', data: {
      'phone': phone,
      'password': password,
    }) as Map<String, dynamic>;
    final tokens = TokenResponse.fromJson(data);
    await _persist(tokens);
    return tokens;
  }

  Future<AppUser> me() async {
    final data = await _api.get('/users/me') as Map<String, dynamic>;
    return AppUser.fromJson(data);
  }

  Future<AppUser> updateProfile({String? fullName, String? email, String? locale}) async {
    final data = await _api.patch('/users/me', data: {
      'fullName': ?fullName,
      'email': ?email,
      'locale': ?locale,
    }) as Map<String, dynamic>;
    return AppUser.fromJson(data);
  }

  Future<void> setPins({String? emergencyPin, String? duressPin}) async {
    await _api.post('/users/me/pins', data: {
      'emergencyPin': ?emergencyPin,
      'duressPin': ?duressPin,
    });
  }

  /// Returns "EMERGENCY", "DURESS" or "INVALID".
  Future<String> verifyPin(String pin) async {
    final data = await _api.post('/users/me/pins/verify', data: {'pin': pin})
        as Map<String, dynamic>;
    return data['result'] as String? ?? 'INVALID';
  }

  Future<void> deleteAccount() async {
    await _api.delete('/users/me');
    await _api.tokens.clear();
  }

  /// Best-effort server-side revoke, then always clears local tokens.
  Future<void> logout() async {
    try {
      final refresh = await _api.tokens.readRefreshToken();
      if (refresh != null && refresh.isNotEmpty) {
        await _api.post('/auth/logout', data: {'refreshToken': refresh});
      }
    } catch (_) {
      // Logout must succeed locally even when the server is unreachable.
    }
    await _api.tokens.clear();
  }

  Future<void> _persist(TokenResponse tokens) => _api.tokens.saveTokens(
        accessToken: tokens.accessToken,
        refreshToken: tokens.refreshToken,
      );
}

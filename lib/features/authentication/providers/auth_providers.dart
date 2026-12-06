import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/models/user.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/providers/core_providers.dart';
import '../data/auth_repository.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

class AuthState {
  const AuthState({
    required this.status,
    this.user,
    this.onboardingCompleted = false,
  });

  final AuthStatus status;
  final AppUser? user;
  final bool onboardingCompleted;

  bool get isAuthenticated => status == AuthStatus.authenticated;
  bool get isUnknown => status == AuthStatus.unknown;

  AuthState copyWith({
    AuthStatus? status,
    AppUser? user,
    bool? onboardingCompleted,
    bool clearUser = false,
  }) =>
      AuthState(
        status: status ?? this.status,
        user: clearUser ? null : (user ?? this.user),
        onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      );
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(apiClientProvider)),
);

final authControllerProvider =
    StateNotifierProvider<AuthController, AuthState>((ref) => AuthController(ref));

class AuthController extends StateNotifier<AuthState> {
  AuthController(this._ref) : super(const AuthState(status: AuthStatus.unknown)) {
    bootstrap();
  }

  final Ref _ref;
  static const String _onboardingKey = 'onboarding_completed';

  AuthRepository get _repo => _ref.read(authRepositoryProvider);
  SharedPreferences get _prefs => _ref.read(sharedPreferencesProvider);
  ApiClient get _api => _ref.read(apiClientProvider);

  bool get _onboardingCompleted => _prefs.getBool(_onboardingKey) ?? false;

  /// Resolves the initial auth state from stored tokens exactly once.
  Future<void> bootstrap() async {
    final access = await _api.tokens.readAccessToken();
    final refresh = await _api.tokens.readRefreshToken();
    if (access == null && refresh == null) {
      state = AuthState(
        status: AuthStatus.unauthenticated,
        onboardingCompleted: _onboardingCompleted,
      );
      return;
    }
    try {
      final user = await _repo.me();
      state = AuthState(
        status: AuthStatus.authenticated,
        user: user,
        onboardingCompleted: _onboardingCompleted,
      );
    } on ApiException {
      // Tokens are unusable and could not be refreshed — start clean.
      await _api.tokens.clear();
      state = AuthState(
        status: AuthStatus.unauthenticated,
        onboardingCompleted: _onboardingCompleted,
      );
    }
  }

  Future<void> login({required String phone, required String password}) async {
    final tokens = await _repo.login(phone: phone, password: password);
    state = AuthState(
      status: AuthStatus.authenticated,
      user: tokens.user,
      onboardingCompleted: _onboardingCompleted,
    );
  }

  Future<void> register({
    required String fullName,
    required String phone,
    String? email,
    required String password,
    required String otp,
  }) async {
    final tokens = await _repo.register(
      fullName: fullName,
      phone: phone,
      email: email,
      password: password,
      otp: otp,
    );
    state = AuthState(
      status: AuthStatus.authenticated,
      user: tokens.user,
      onboardingCompleted: _onboardingCompleted,
    );
  }

  /// Requests a verification code to create a new account, delivered to [email].
  Future<OtpResponse> requestRegistrationOtp(String phone, String email) =>
      _repo.requestRegistrationOtp(phone, email);

  /// Requests a verification code to reset a forgotten password.
  Future<OtpResponse> requestPasswordResetOtp(String phone) =>
      _repo.requestPasswordResetOtp(phone);

  /// Completes a password reset. Does not change the session — the user is signed out.
  Future<void> resetPassword({
    required String phone,
    required String otp,
    required String newPassword,
  }) =>
      _repo.resetPassword(phone: phone, otp: otp, newPassword: newPassword);

  Future<void> completeOnboarding() async {
    await _prefs.setBool(_onboardingKey, true);
    state = state.copyWith(onboardingCompleted: true);
  }

  void updateUser(AppUser user) => state = state.copyWith(user: user);

  Future<void> logout() async {
    await _repo.logout();
    state = AuthState(
      status: AuthStatus.unauthenticated,
      onboardingCompleted: _onboardingCompleted,
    );
  }

  /// Called by the API client when a 401 cannot be recovered.
  void onSessionExpired() {
    if (state.status == AuthStatus.unauthenticated) return;
    state = AuthState(
      status: AuthStatus.unauthenticated,
      onboardingCompleted: _onboardingCompleted,
    );
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/authentication/providers/auth_providers.dart';
import '../network/api_client.dart';
import '../services/connectivity_service.dart';
import '../services/local_cache.dart';
import '../services/location_service.dart';
import '../services/native_bridge.dart';
import '../services/notification_service.dart';
import '../services/secure_storage.dart';
import '../services/websocket_service.dart';

/// Overridden in `main()` once preferences are loaded.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('sharedPreferencesProvider must be overridden'),
);

final tokenStoreProvider = Provider<TokenStore>((ref) => SecureStorage());

final localCacheProvider = Provider<LocalCache>((ref) => LocalCache());

final nativeBridgeProvider = Provider<NativeBridge>((ref) => NativeBridge());

final locationServiceProvider = Provider<LocationService>((ref) => const LocationService());

final connectivityServiceProvider =
    Provider<ConnectivityService>((ref) => ConnectivityService());

final notificationServiceProvider =
    Provider<NotificationService>((ref) => NotificationService());

final websocketServiceProvider = Provider<WebSocketService>((ref) {
  final service = WebSocketService();
  ref.onDispose(service.dispose);
  return service;
});

/// The single HTTP client. On an unrecoverable 401 it signals the auth controller to
/// drop the session so the router redirects back to the welcome screen.
final apiClientProvider = Provider<ApiClient>((ref) {
  final store = ref.watch(tokenStoreProvider);
  return ApiClient(
    tokenStore: store,
    onAuthFailure: () => ref.read(authControllerProvider.notifier).onSessionExpired(),
  );
});

/// Live connectivity, seeded with a first reading.
final connectivityProvider = StreamProvider<ConnectivityState>((ref) async* {
  final service = ref.watch(connectivityServiceProvider);
  yield await service.current();
  yield* service.changes();
});

/// A one-shot current location fix, used for status chips and nearby lookups.
final currentLocationProvider = FutureProvider.autoDispose<LocationResult>((ref) async {
  return ref.watch(locationServiceProvider).getCurrentFix();
});

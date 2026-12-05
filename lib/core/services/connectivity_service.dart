import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';

/// Connectivity state derived from `connectivity_plus`.
///
/// [isOnline] is best-effort: connectivity_plus reports the transport, not real
/// reachability, so the app still treats API failures as authoritative.
class ConnectivityState {
  const ConnectivityState({required this.isOnline, required this.transports});

  final bool isOnline;
  final List<ConnectivityResult> transports;

  static const ConnectivityState unknown =
      ConnectivityState(isOnline: true, transports: []);

  String get label {
    if (isOnline) {
      final hasWifi = transports.contains(ConnectivityResult.wifi);
      final hasMobile = transports.contains(ConnectivityResult.mobile);
      if (hasWifi) return 'Wi-Fi';
      if (hasMobile) return 'Mobile data';
      if (transports.contains(ConnectivityResult.ethernet)) return 'Ethernet';
      return 'Online';
    }
    return 'Offline';
  }
}

class ConnectivityService {
  ConnectivityService({Connectivity? connectivity})
      : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  Future<ConnectivityState> current() async {
    try {
      final results = await _connectivity.checkConnectivity();
      return _toState(results);
    } catch (_) {
      return ConnectivityState.unknown;
    }
  }

  Stream<ConnectivityState> changes() =>
      _connectivity.onConnectivityChanged.map(_toState);

  ConnectivityState _toState(List<ConnectivityResult> results) {
    final online = results.any((r) =>
        r == ConnectivityResult.wifi ||
        r == ConnectivityResult.mobile ||
        r == ConnectivityResult.ethernet ||
        r == ConnectivityResult.vpn);
    return ConnectivityState(isOnline: online, transports: results);
  }
}

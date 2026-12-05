import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/models/protection.dart';
import '../../../core/providers/core_providers.dart';

/// User-configured protection settings, persisted locally so they survive restarts.
final protectionOptionsProvider =
    StateNotifierProvider<ProtectionOptionsNotifier, ProtectionOptions>(
  (ref) => ProtectionOptionsNotifier(ref.read(sharedPreferencesProvider)),
);

class ProtectionOptionsNotifier extends StateNotifier<ProtectionOptions> {
  ProtectionOptionsNotifier(this._prefs)
      : super(_read(_prefs));

  final SharedPreferences _prefs;
  static const String _key = 'protection_options';

  static ProtectionOptions _read(SharedPreferences prefs) {
    final raw = prefs.getString(_key);
    if (raw == null) return const ProtectionOptions();
    try {
      return ProtectionOptions.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const ProtectionOptions();
    }
  }

  Future<void> update(ProtectionOptions options) async {
    state = options;
    await _prefs.setString(_key, jsonEncode(options.toJson()));
  }
}

/// Live protection status, sourced from the native layer. Never synthesises a
/// "protected" state — [ProtectionStatus.unavailable] is used whenever the channel
/// is missing.
final protectionStatusProvider =
    StateNotifierProvider<ProtectionStatusNotifier, ProtectionStatus>(
  (ref) => ProtectionStatusNotifier(ref),
);

class ProtectionStatusNotifier extends StateNotifier<ProtectionStatus> {
  ProtectionStatusNotifier(this._ref) : super(ProtectionStatus.unavailable) {
    refresh();
  }

  final Ref _ref;
  Timer? _poll;

  Future<ProtectionStatus> refresh() async {
    final bridge = _ref.read(nativeBridgeProvider);
    final status = await bridge.protectionStatus();
    if (mounted) state = status;
    return status;
  }

  /// Starts the background service and returns the *native* result. The caller is
  /// responsible for surfacing a failure — no green state is assumed.
  Future<NativeActionResult> start(ProtectionOptions options) async {
    final bridge = _ref.read(nativeBridgeProvider);
    final result = await bridge.startProtectionService(options);
    _startPolling();
    await refresh();
    return result;
  }

  Future<NativeActionResult> stop() async {
    final bridge = _ref.read(nativeBridgeProvider);
    final result = await bridge.stopProtectionService();
    _stopPolling();
    await refresh();
    return result;
  }

  void _startPolling() {
    _poll ??= Timer.periodic(const Duration(seconds: 20), (_) => refresh());
  }

  void _stopPolling() {
    _poll?.cancel();
    _poll = null;
  }

  @override
  void dispose() {
    _stopPolling();
    super.dispose();
  }
}

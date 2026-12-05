import 'dart:async';

import 'package:battery_plus/battery_plus.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/emergency.dart';
import '../../../core/models/protection.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/services/native_bridge.dart';
import '../../emergency_contacts/providers/contact_providers.dart';
import '../../protection_mode/providers/protection_providers.dart';
import '../data/emergency_repository.dart';

enum EmergencyPhase { idle, countdown, raising, active, failed }

class EmergencyState {
  const EmergencyState({
    this.phase = EmergencyPhase.idle,
    this.remainingSeconds = 0,
    this.pendingTrigger,
    this.silent = false,
    this.incident,
    this.detail,
    this.errorMessage,
    this.smsResults = const [],
    this.recordingStatus,
  });

  final EmergencyPhase phase;
  final int remainingSeconds;
  final String? pendingTrigger;
  final bool silent;
  final Incident? incident;
  final IncidentDetail? detail;
  final String? errorMessage;
  final List<SmsDispatchResult> smsResults;
  final String? recordingStatus;

  bool get isBusy =>
      phase == EmergencyPhase.countdown ||
      phase == EmergencyPhase.raising ||
      phase == EmergencyPhase.active;

  EmergencyState copyWith({
    EmergencyPhase? phase,
    int? remainingSeconds,
    String? pendingTrigger,
    bool? silent,
    Incident? incident,
    IncidentDetail? detail,
    String? errorMessage,
    List<SmsDispatchResult>? smsResults,
    String? recordingStatus,
    bool clearIncident = false,
    bool clearError = false,
  }) =>
      EmergencyState(
        phase: phase ?? this.phase,
        remainingSeconds: remainingSeconds ?? this.remainingSeconds,
        pendingTrigger: pendingTrigger ?? this.pendingTrigger,
        silent: silent ?? this.silent,
        incident: clearIncident ? null : (incident ?? this.incident),
        detail: clearIncident ? null : (detail ?? this.detail),
        errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
        smsResults: smsResults ?? this.smsResults,
        recordingStatus: recordingStatus ?? this.recordingStatus,
      );
}

final emergencyRepositoryProvider =
    Provider<EmergencyRepository>((ref) => EmergencyRepository(ref.watch(apiClientProvider)));

/// The single source of truth for the SOS flow. *Every* trigger (manual, shake,
/// voice, volume key, fall, duress) funnels through [EmergencyController.raise].
final emergencyControllerProvider =
    StateNotifierProvider<EmergencyController, EmergencyState>(
  (ref) => EmergencyController(ref),
);

class EmergencyController extends StateNotifier<EmergencyState> {
  EmergencyController(this._ref) : super(const EmergencyState());

  final Ref _ref;
  Timer? _timer;

  EmergencyRepository get _repo => _ref.read(emergencyRepositoryProvider);
  NativeBridge get _bridge => _ref.read(nativeBridgeProvider);

  /// Raises an emergency. [triggerType] must be a backend `TriggerType`.
  ///
  /// The duress PIN deliberately skips the visible countdown so no conspicuous SOS
  /// screen appears — the alert is dispatched silently and immediately.
  Future<void> raise(String triggerType, {bool? silent, String? note}) async {
    if (state.isBusy) return;
    _timer?.cancel();
    final isDuress = triggerType == 'DURESS_PIN';
    final options = _ref.read(protectionOptionsProvider);
    final useSilent = silent ?? (isDuress ? true : options.silent);
    final countdown = isDuress ? 0 : options.countdownSeconds;
    state = EmergencyState(
      phase: EmergencyPhase.countdown,
      remainingSeconds: countdown,
      pendingTrigger: triggerType,
      silent: useSilent,
    );
    if (countdown <= 0) {
      await _dispatch(note);
      return;
    }
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final remaining = state.remainingSeconds - 1;
      if (remaining <= 0) {
        timer.cancel();
        _dispatch(note);
      } else {
        state = state.copyWith(remainingSeconds: remaining);
      }
    });
  }

  void cancelCountdown() {
    _timer?.cancel();
    state = const EmergencyState();
  }

  Future<void> _dispatch(String? note) async {
    final trigger = state.pendingTrigger ?? 'MANUAL';
    state = state.copyWith(phase: EmergencyPhase.raising);
    try {
      final location = await _ref.read(locationServiceProvider).getCurrentFix();
      final battery = await _batteryLevel();
      final network = await _networkType();
      final incident = await _repo.raise(RaiseIncidentRequest(
        triggerType: trigger,
        silent: state.silent,
        latitude: location.fix?.latitude,
        longitude: location.fix?.longitude,
        accuracy: location.fix?.accuracy,
        locationTimestamp: location.fix?.timestamp,
        batteryLevel: battery,
        networkType: network,
        note: note,
      ));
      state = state.copyWith(phase: EmergencyPhase.active, incident: incident);
      await refreshDetail();
      await _dispatchSms(incident);
      await _maybeStartRecording(incident);
    } catch (e) {
      state = state.copyWith(phase: EmergencyPhase.failed, errorMessage: _messageFor(e));
    }
  }

  /// Sends the alert SMS natively and reports each recipient's real delivery state.
  Future<void> _dispatchSms(Incident incident) async {
    final notifications =
        (state.detail?.notifications ?? const <IncidentNotification>[])
            .where((n) => n.channel == 'SMS')
            .toList();

    final message = _buildMessage(incident);
    List<SmsDispatchResult> results;
    if (notifications.isNotEmpty) {
      results = await _bridge.sendSms(
        incidentId: incident.id,
        message: message,
        contacts: [
          for (final n in notifications) (id: n.id, phone: n.recipient ?? ''),
        ],
      );
    } else {
      // No server-side notification rows yet: fall back to the contact list so the
      // SMS still goes out, but we cannot post per-recipient status.
      final contacts = await _ref.read(contactRepositoryProvider).list();
      results = await _bridge.sendSms(
        incidentId: incident.id,
        message: message,
        contacts: [for (final c in contacts) (id: c.id, phone: c.phone)],
      );
    }
    state = state.copyWith(smsResults: results);

    for (final result in results) {
      if (notifications.isEmpty) break;
      try {
        await _repo.reportNotificationStatus(
          incident.id,
          result.contactId,
          status: _normaliseSmsStatus(result.status),
          detail: result.detail,
        );
      } catch (_) {
        // Reporting status is best-effort; the native result is still shown.
      }
    }
    if (notifications.isNotEmpty) await refreshDetail();
  }

  Future<void> _maybeStartRecording(Incident incident) async {
    final options = _ref.read(protectionOptionsProvider);
    if (!options.recordAudio && !options.recordVideo) return;
    final result = await _bridge.startRecording(
      incidentId: incident.id,
      audio: options.recordAudio,
      video: options.recordVideo,
    );
    final status = (result.available && result.success)
        ? 'RECORDING'
        : (result.available ? 'FAILED' : 'NONE');
    state = state.copyWith(recordingStatus: status);
    try {
      await _repo.reportRecording(incident.id, status);
      await refreshDetail();
    } catch (_) {
      // ignore — the incident itself already exists
    }
  }

  Future<void> refreshDetail() async {
    final incident = state.incident;
    if (incident == null) return;
    try {
      final detail = await _repo.detail(incident.id);
      if (mounted) {
        state = state.copyWith(detail: detail, incident: detail.incident);
      }
    } catch (_) {
      // keep the last known detail
    }
  }

  Future<void> cancelIncident() => _close('cancel');

  Future<void> resolveIncident() => _close('resolve');

  Future<void> markFalseAlarm() => _close('false-alarm');

  Future<void> _close(String action) async {
    final incident = state.incident;
    if (incident == null) return;
    try {
      switch (action) {
        case 'cancel':
          await _repo.cancel(incident.id);
          break;
        case 'resolve':
          await _repo.resolve(incident.id);
          break;
        case 'false-alarm':
          await _repo.falseAlarm(incident.id);
          break;
      }
      await _bridge.stopRecording(incidentId: incident.id);
    } catch (e) {
      state = state.copyWith(errorMessage: _messageFor(e));
      return;
    }
    state = const EmergencyState();
  }

  void reset() {
    _timer?.cancel();
    state = const EmergencyState();
  }

  String _buildMessage(Incident incident) {
    final lat = incident.latitude;
    final lng = incident.longitude;
    final buffer = StringBuffer()
      ..write('NIRVIKA EMERGENCY ALERT. ')
      ..write('Incident code ${incident.incidentCode}. ');
    if (lat != null && lng != null) {
      buffer.write('Location: https://maps.google.com/?q=$lat,$lng');
    } else {
      buffer.write('Location unavailable at trigger time.');
    }
    return buffer.toString();
  }

  Future<int?> _batteryLevel() async {
    try {
      return await Battery().batteryLevel;
    } catch (_) {
      return null;
    }
  }

  Future<String?> _networkType() async {
    try {
      final state = await _ref.read(connectivityServiceProvider).current();
      if (!state.isOnline) return 'offline';
      if (state.transports.contains(ConnectivityResult.wifi)) return 'wifi';
      if (state.transports.contains(ConnectivityResult.mobile)) return 'mobile';
      return 'online';
    } catch (_) {
      return null;
    }
  }

  static String _normaliseSmsStatus(String raw) {
    const valid = {'QUEUED', 'SUBMITTED', 'DELIVERED', 'FAILED', 'UNKNOWN', 'ACKNOWLEDGED'};
    final upper = raw.toUpperCase();
    if (valid.contains(upper)) return upper;
    if (upper == 'SENT') return 'SUBMITTED';
    return 'UNKNOWN';
  }

  static String _messageFor(Object error) {
    if (error is ApiException) return error.message;
    return 'Could not raise the emergency: $error';
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

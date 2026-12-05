import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/protection.dart';

/// Dart side of the native Android protection layer.
///
/// Channel contract (owned by the Kotlin workstream):
///   * MethodChannel `com.nirvika/native`
///       - `protectionStatus`            -> `Map<String,dynamic>`
///       - `startProtectionService`      -> `Map<String,dynamic>` { status, success, message }
///       - `stopProtectionService`       -> `Map<String,dynamic>` { status, success, message }
///       - `startRecording`              -> `Map<String,dynamic>` { status, success, message }
///       - `stopRecording`               -> `Map<String,dynamic>` { status, success, message }
///       - `sendSms`                     -> `List<Map<String,dynamic>>`  (per-recipient)
///   * EventChannel `com.nirvika/events` -> detection events
///       { type: SHAKE|FALL|VOICE_PHRASE|VOLUME_BUTTON, magnitude?, at }
///
/// HONESTY: this class never fabricates success. If the channel is missing
/// (desktop, tests, or a build without the native layer) every method returns an
/// explicit "unavailable" result and the event stream simply stays silent.
class NativeBridge {
  NativeBridge({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
  })  : _method = methodChannel ?? const MethodChannel(methodChannelName),
        _events = eventChannel ?? const EventChannel(eventChannelName);

  static const String methodChannelName = 'com.nirvika/native';
  static const String eventChannelName = 'com.nirvika/events';

  final MethodChannel _method;
  final EventChannel _events;

  Stream<NativeDetectionEvent>? _detections;

  /// Broadcast stream of detection events. Silent (but usable) when the native
  /// EventChannel is unavailable.
  Stream<NativeDetectionEvent> get detections {
    _detections ??= _events
        .receiveBroadcastStream()
        .map<NativeDetectionEvent>(NativeDetectionEvent.from)
        .handleError((Object error) {
      debugPrint('Native event channel error: $error');
    }).asBroadcastStream();
    return _detections!;
  }

  /// Returns true when the native layer answers a lightweight probe.
  Future<bool> isPlatformAvailable() async {
    try {
      final result = await _method.invokeMethod<bool>('ping');
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Reads the *real* protection status from the native layer.
  Future<ProtectionStatus> protectionStatus() async {
    try {
      final result = await _method.invokeMethod<dynamic>('protectionStatus');
      if (result is Map) {
        return ProtectionStatus.fromNative(result);
      }
      return ProtectionStatus.unavailable;
    } on MissingPluginException {
      return ProtectionStatus.unavailable;
    } on PlatformException catch (e) {
      return ProtectionStatus.fromNative({
        'running': false,
        'notificationsEnabled': false,
        'reason': 'Native error: ${e.message ?? e.code}',
      });
    }
  }

  Future<NativeActionResult> startProtectionService(ProtectionOptions options) =>
      _invokeAction('startProtectionService', options.toNativeMap());

  Future<NativeActionResult> stopProtectionService() =>
      _invokeAction('stopProtectionService', const {});

  Future<NativeActionResult> startRecording({
    required String incidentId,
    required bool audio,
    required bool video,
  }) =>
      _invokeAction('startRecording', {
        'incidentId': incidentId,
        'audio': audio,
        'video': video,
      });

  Future<NativeActionResult> stopRecording({String? incidentId}) =>
      _invokeAction('stopRecording', {'incidentId': incidentId});

  /// Sends the alert SMS to each contact natively (the platform holds the SEND_SMS
  /// capability). Returns the per-recipient delivery state reported by the OS.
  Future<List<SmsDispatchResult>> sendSms({
    required String incidentId,
    required String message,
    required List<({String id, String phone})> contacts,
  }) async {
    if (contacts.isEmpty) return const [];
    try {
      final result = await _method.invokeMethod<dynamic>('sendSms', {
        'incidentId': incidentId,
        'message': message,
        'recipients': [
          for (final c in contacts) {'contactId': c.id, 'phone': c.phone},
        ],
      });
      if (result is List) {
        return result
            .whereType<Map>()
            .map((m) => SmsDispatchResult.fromNative(m.cast<dynamic, dynamic>()))
            .toList(growable: false);
      }
      // The channel answered but with an unexpected payload: report UNKNOWN rather
      // than inventing a success.
      return [
        for (final c in contacts)
          SmsDispatchResult(
            contactId: c.id,
            recipient: c.phone,
            status: 'UNKNOWN',
            detail: 'Native layer returned an unexpected SMS result.',
          ),
      ];
    } on MissingPluginException {
      return [
        for (final c in contacts)
          SmsDispatchResult(
            contactId: c.id,
            recipient: c.phone,
            status: 'UNKNOWN',
            detail: 'Native SMS channel unavailable.',
          ),
      ];
    } on PlatformException catch (e) {
      return [
        for (final c in contacts)
          SmsDispatchResult(
            contactId: c.id,
            recipient: c.phone,
            status: 'FAILED',
            detail: e.message ?? e.code,
          ),
      ];
    }
  }

  Future<NativeActionResult> _invokeAction(String method, Map<String, dynamic> args) async {
    try {
      final result = await _method.invokeMethod<dynamic>(method, args);
      if (result is Map) {
        return NativeActionResult.fromNative(result.cast<dynamic, dynamic>());
      }
      if (result is bool) {
        return NativeActionResult(
          available: true,
          success: result,
          status: result ? 'OK' : 'FAILED',
        );
      }
      return NativeActionResult.unavailable;
    } on MissingPluginException {
      return NativeActionResult.unavailable;
    } on PlatformException catch (e) {
      return NativeActionResult(
        available: true,
        success: false,
        status: 'ERROR',
        message: e.message ?? e.code,
      );
    }
  }
}

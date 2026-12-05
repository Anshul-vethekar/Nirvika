import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../config/app_config.dart';

/// A deliberately minimal STOMP-over-WebSocket subscriber.
///
/// The backend exposes a STOMP endpoint at `/ws`. This client performs the CONNECT
/// handshake, SUBSCRIBEs to a destination and parses MESSAGE frames into decoded JSON
/// maps. It is best-effort: on any failure it marks itself disconnected and reports
/// the reason rather than silently appearing connected.
class WebSocketService {
  WebSocketService({String? wsBaseUrl}) : _wsBaseUrl = wsBaseUrl ?? AppConfig.wsBaseUrl;

  final String _wsBaseUrl;
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  final _buffer = StringBuffer();

  final _messages = StreamController<Map<String, dynamic>>.broadcast();
  final _status = StreamController<bool>.broadcast();

  bool _connected = false;
  String? _lastError;
  int _subCounter = 0;

  Stream<Map<String, dynamic>> get messages => _messages.stream;
  Stream<bool> get connectionStatus => _status.stream;
  bool get connected => _connected;
  String? get lastError => _lastError;

  Future<void> connect({List<String> destinations = const []}) async {
    if (_connected) return;
    try {
      final uri = Uri.parse(_wsBaseUrl).replace(path: '/ws');
      _channel = WebSocketChannel.connect(uri);
      await _channel!.ready;
      _connected = true;
      _lastError = null;
      _sendFrame('CONNECT', {
        'accept-version': '1.2',
        'host': uri.host,
      });
      for (final destination in destinations) {
        subscribe(destination);
      }
      _subscription = _channel!.stream.listen(
        _onData,
        onError: (Object e) {
          _lastError = 'WebSocket error: $e';
          _setConnected(false);
        },
        onDone: () => _setConnected(false),
        cancelOnError: false,
      );
      _status.add(true);
    } catch (e) {
      _lastError = 'WebSocket unavailable: $e';
      _setConnected(false);
    }
  }

  void subscribe(String destination) {
    final id = 'sub-${_subCounter++}';
    _sendFrame('SUBSCRIBE', {'id': id, 'destination': destination});
  }

  void _sendFrame(String command, Map<String, String> headers, [String body = '']) {
    final frame = StringBuffer()..write(command);
    headers.forEach((k, v) => frame.write('\n$k:$v'));
    frame.write('\n\n$body\x00');
    try {
      _channel?.sink.add(frame.toString());
    } catch (e) {
      _lastError = 'Failed to send STOMP frame: $e';
    }
  }

  void _onData(dynamic data) {
    if (data is! String) return;
    _buffer.write(data);
    var raw = _buffer.toString();
    var terminator = raw.indexOf('\x00');
    while (terminator != -1) {
      final frame = raw.substring(0, terminator);
      raw = raw.substring(terminator + 1);
      _parseFrame(frame);
      terminator = raw.indexOf('\x00');
    }
    _buffer
      ..clear()
      ..write(raw);
  }

  void _parseFrame(String frame) {
    final separator = frame.indexOf('\n\n');
    final headerBlock = separator == -1 ? frame : frame.substring(0, separator);
    final body = separator == -1 ? '' : frame.substring(separator + 2);
    final lines = headerBlock.split('\n');
    if (lines.isEmpty) return;
    final command = lines.first.trim();
    if (command == 'MESSAGE' && body.isNotEmpty) {
      try {
        final decoded = jsonDecode(body);
        if (decoded is Map<String, dynamic>) {
          _messages.add(decoded);
        }
      } catch (e) {
        debugPrint('WebSocketService: could not decode frame body: $e');
      }
    }
  }

  void _setConnected(bool value) {
    if (_connected == value) return;
    _connected = value;
    _status.add(value);
  }

  Future<void> dispose() async {
    await _subscription?.cancel();
    try {
      await _channel?.sink.close();
    } catch (_) {
      // ignore
    }
    _connected = false;
    await _messages.close();
    await _status.close();
  }
}

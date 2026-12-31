import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Reads the number of GNSS satellites currently used in the Android fix.
///
/// The Android implementation is installed by the repository's generated
/// Android build workflow. Other platforms safely report an unavailable value.
class GpsSatelliteService {
  static const MethodChannel _channel = MethodChannel('gps_bahar/satellites');

  final ValueNotifier<int?> _satelliteCount = ValueNotifier<int?>(null);

  ValueListenable<int?> get satelliteCount => _satelliteCount;

  bool _requested = false;
  bool _disposed = false;
  int _generation = 0;

  Future<void> start() async {
    if (_disposed) return;

    _requested = true;
    final generation = ++_generation;
    _channel.setMethodCallHandler(_handlePlatformCall);

    try {
      final count = await _channel.invokeMethod<int>('start');
      if (!_requested || generation != _generation || _disposed) {
        await _invokeStop();
        return;
      }
      _satelliteCount.value = _validatedCount(count);
    } on MissingPluginException catch (error) {
      if (_requested && generation == _generation && !_disposed) {
        _requested = false;
        _satelliteCount.value = null;
        _channel.setMethodCallHandler(null);
      }
      debugPrint('GNSS satellite reporting is unavailable: $error');
    } on PlatformException catch (error, stackTrace) {
      if (_requested && generation == _generation && !_disposed) {
        _requested = false;
        _satelliteCount.value = null;
        _channel.setMethodCallHandler(null);
      }
      debugPrint('Unable to start GNSS satellite reporting: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  Future<dynamic> _handlePlatformCall(MethodCall call) async {
    if (call.method != 'satelliteCountChanged' || !_requested || _disposed) {
      return null;
    }

    _satelliteCount.value = _validatedCount(call.arguments);
    return null;
  }

  int? _validatedCount(Object? value) {
    if (value is int && value >= 0) return value;
    return null;
  }

  Future<void> stop() async {
    if (_disposed) return;

    _requested = false;
    _generation++;
    _satelliteCount.value = null;
    _channel.setMethodCallHandler(null);
    await _invokeStop();
  }

  Future<void> _invokeStop() async {
    try {
      await _channel.invokeMethod<void>('stop');
    } on MissingPluginException catch (error) {
      debugPrint('GNSS satellite channel is not installed: $error');
    } on PlatformException catch (error, stackTrace) {
      debugPrint('Unable to stop GNSS satellite reporting: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  void dispose() {
    if (_disposed) return;

    _requested = false;
    _disposed = true;
    _generation++;
    _satelliteCount.value = null;
    _channel.setMethodCallHandler(null);
    unawaited(_invokeStop());
    _satelliteCount.dispose();
  }
}

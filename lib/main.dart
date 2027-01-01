import 'dart:ui' show PlatformDispatcher;

import 'package:material_ui/material_ui.dart';
import 'package:maplibre/maplibre.dart' as ml;

import 'app/gps_bahar_app.dart';

void main() {
  ml.MapLibreNetwork.userAgent =
      'GPS-Bahar/1.0.0 (https://github.com/HassanAmazighe2024/gps-bahar)';
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    debugPrint('GPS BAHAR Flutter error: ${details.exceptionAsString()}');
    if (details.stack != null) debugPrintStack(stackTrace: details.stack);
  };
  PlatformDispatcher.instance.onError = (error, stackTrace) {
    debugPrint('GPS BAHAR platform error: $error');
    debugPrintStack(stackTrace: stackTrace);
    return false;
  };
  runApp(const GpsBaharApp());
}

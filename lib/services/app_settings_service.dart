import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:screen_brightness/screen_brightness.dart';

import '../models/app_settings.dart';
import '../models/mark_type.dart';
import '../utils/coordinate_formatter.dart';
import '../utils/distance_formatter.dart';

/// Loads and saves the user's display preferences independently from GPS data.
class AppSettingsController extends ChangeNotifier {
  AppSettingsController({this.onLocalChanged});

  final Future<void> Function()? onLocalChanged;

  AppSettings _settings = const AppSettings();
  Future<void> _saveQueue = Future<void>.value();
  final Completer<void> _loadCompleter = Completer<void>();
  bool _loaded = false;

  AppSettings get settings => _settings;
  bool get isLoaded => _loaded;
  Future<void> get ready => _loadCompleter.future;

  static const String _fileName = 'gps_bahar_settings.json';

  Future<File> _settingsFile() async {
    final directory = await getApplicationDocumentsDirectory();
    return File('${directory.path}/$_fileName');
  }

  Future<void> reload() => load();

  Future<void> load() async {
    try {
      final file = await _settingsFile();
      if (await file.exists()) {
        final source = await file.readAsString();
        if (source.trim().isNotEmpty) {
          final decoded = jsonDecode(source);
          if (decoded is Map<String, dynamic>) {
            _settings = AppSettings.fromJson(decoded);
          } else {
            debugPrint('GPS Bahar settings file has an invalid structure.');
          }
        }
      }
    } catch (error, stackTrace) {
      debugPrint('Unable to load GPS Bahar settings: $error');
      debugPrintStack(stackTrace: stackTrace);
    }

    _loaded = true;
    if (!_loadCompleter.isCompleted) _loadCompleter.complete();
    notifyListeners();
    await applyBrightness();
  }

  Future<void> setLanguage(AppLanguage value) {
    return _update(_settings.copyWith(language: value));
  }

  Future<void> setDistanceUnit(DistanceUnit value) {
    return _update(_settings.copyWith(distanceUnit: value));
  }

  Future<void> setCoordinateFormat(CoordinateFormat value) {
    return _update(_settings.copyWith(coordinateFormat: value));
  }

  Future<void> setBrightnessMode(BrightnessMode value) async {
    await _update(_settings.copyWith(brightnessMode: value));
    await applyBrightness();
  }

  Future<void> setCompassStyle(CompassStyle value) {
    return _update(_settings.copyWith(compassStyle: value));
  }

  Future<void> setCompassFields(List<String> values) {
    return _update(_settings.copyWith(compassFields: values));
  }

  /// Remembers the next MARK dialog's default without rebuilding the map.
  Future<void> setLastMarkType(MarkType value) {
    _settings = _settings.copyWith(lastMarkType: value);
    return _save();
  }

  Future<void> reset() async {
    await _update(const AppSettings());
    await applyBrightness();
  }

  Future<void> _update(AppSettings next) async {
    _settings = next;
    notifyListeners();
    await _save();
  }

  Future<void> _save() {
    final snapshot = _settings;
    _saveQueue = _saveQueue.then((_) async {
      try {
        final file = await _settingsFile();
        await file.writeAsString(jsonEncode(snapshot.toJson()), flush: true);
        await onLocalChanged?.call();
      } catch (error, stackTrace) {
        debugPrint('Unable to save GPS Bahar settings: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    });
    return _saveQueue;
  }

  Future<void> applyBrightness() async {
    try {
      switch (_settings.brightnessMode) {
        case BrightnessMode.system:
          await ScreenBrightness.instance.resetApplicationScreenBrightness();
          break;
        case BrightnessMode.daylight:
          await ScreenBrightness.instance.setApplicationScreenBrightness(1);
          break;
        case BrightnessMode.standard:
          await ScreenBrightness.instance.setApplicationScreenBrightness(0.75);
          break;
        case BrightnessMode.night:
          await ScreenBrightness.instance.setApplicationScreenBrightness(0.3);
          break;
      }
    } catch (error, stackTrace) {
      debugPrint('Unable to apply GPS Bahar screen brightness: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }
}

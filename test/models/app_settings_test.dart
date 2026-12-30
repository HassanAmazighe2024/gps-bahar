import 'package:flutter_test/flutter_test.dart';
import 'package:gps_bahar/models/app_settings.dart';
import 'package:gps_bahar/utils/coordinate_formatter.dart';
import 'package:gps_bahar/utils/distance_formatter.dart';

void main() {
  group('AppSettings', () {
    test('uses nautical distance and DD MM.MMM as defaults', () {
      const settings = AppSettings();

      expect(settings.language, AppLanguage.arabic);
      expect(settings.distanceUnit, DistanceUnit.nautical);
      expect(
        settings.coordinateFormat,
        CoordinateFormat.degreesDecimalMinutes,
      );
      expect(settings.brightnessMode, BrightnessMode.system);
    });

    test('round-trips selected settings through JSON', () {
      const settings = AppSettings(
        language: AppLanguage.english,
        distanceUnit: DistanceUnit.kilometres,
        coordinateFormat: CoordinateFormat.decimalDegrees,
        brightnessMode: BrightnessMode.daylight,
      );

      final restored = AppSettings.fromJson(settings.toJson());

      expect(restored.language, AppLanguage.english);
      expect(restored.distanceUnit, DistanceUnit.kilometres);
      expect(restored.coordinateFormat, CoordinateFormat.decimalDegrees);
      expect(restored.brightnessMode, BrightnessMode.daylight);
    });

    test('falls back safely for unknown stored values', () {
      final restored = AppSettings.fromJson({
        'language': 'unsupported',
        'distanceUnit': 'unknown',
        'coordinateFormat': 'unknown',
        'brightnessMode': 'unknown',
      });

      expect(restored.language, AppLanguage.arabic);
      expect(restored.distanceUnit, DistanceUnit.nautical);
      expect(
        restored.coordinateFormat,
        CoordinateFormat.degreesDecimalMinutes,
      );
      expect(restored.brightnessMode, BrightnessMode.system);
    });
  });
}

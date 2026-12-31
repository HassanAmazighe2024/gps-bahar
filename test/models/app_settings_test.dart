import 'package:flutter_test/flutter_test.dart';
import 'package:gps_bahar/models/app_settings.dart';
import 'package:gps_bahar/models/mark_type.dart';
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
      expect(settings.compassStyle, CompassStyle.numbers);
      expect(settings.compassFields, AppSettings.defaultCompassFields);
      expect(settings.lastMarkType, isNull);
    });

    test('round-trips selected settings through JSON', () {
      const settings = AppSettings(
        language: AppLanguage.english,
        distanceUnit: DistanceUnit.kilometres,
        coordinateFormat: CoordinateFormat.decimalDegrees,
        brightnessMode: BrightnessMode.daylight,
        compassStyle: CompassStyle.marine,
        compassFields: ['الوجهة', 'المسافة', 'السرعة', 'وقت الوصول'],
        lastMarkType: MarkType.rocks,
      );

      final restored = AppSettings.fromJson(settings.toJson());

      expect(restored.language, AppLanguage.english);
      expect(restored.distanceUnit, DistanceUnit.kilometres);
      expect(restored.coordinateFormat, CoordinateFormat.decimalDegrees);
      expect(restored.brightnessMode, BrightnessMode.daylight);
      expect(restored.compassStyle, CompassStyle.marine);
      expect(
        restored.compassFields,
        const ['الوجهة', 'المسافة', 'السرعة', 'وقت الوصول'],
      );
      expect(restored.lastMarkType, MarkType.rocks);
      expect(
        restored.copyWith(language: AppLanguage.arabic).lastMarkType,
        MarkType.rocks,
      );
    });

    test('falls back safely for unknown stored values', () {
      final restored = AppSettings.fromJson({
        'language': 'unsupported',
        'distanceUnit': 'unknown',
        'coordinateFormat': 'unknown',
        'brightnessMode': 'unknown',
        'lastMarkType': 'not-a-real-mark',
      });

      expect(restored.language, AppLanguage.arabic);
      expect(restored.distanceUnit, DistanceUnit.nautical);
      expect(
        restored.coordinateFormat,
        CoordinateFormat.degreesDecimalMinutes,
      );
      expect(restored.brightnessMode, BrightnessMode.system);
      expect(restored.compassStyle, CompassStyle.numbers);
      expect(restored.compassFields, AppSettings.defaultCompassFields);
      expect(restored.lastMarkType, isNull);
    });

    test('restores compass defaults for old or invalid settings data', () {
      final legacy = AppSettings.fromJson({
        'language': 'english',
        'distanceUnit': 'nautical',
        'coordinateFormat': 'degreesDecimalMinutes',
        'brightnessMode': 'system',
      });
      final invalid = AppSettings.fromJson({
        'compassStyle': 'unknown',
        'compassFields': ['السرعة', 'غير معروف', 'الموقع', 'وقت الوصول'],
      });

      expect(legacy.compassStyle, CompassStyle.numbers);
      expect(legacy.compassFields, AppSettings.defaultCompassFields);
      expect(invalid.compassStyle, CompassStyle.numbers);
      expect(invalid.compassFields, AppSettings.defaultCompassFields);
    });
  });
}

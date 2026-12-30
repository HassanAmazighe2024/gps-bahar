import '../utils/coordinate_formatter.dart';
import '../utils/distance_formatter.dart';

enum AppLanguage { arabic, english }

enum BrightnessMode {
  system,
  daylight,
  standard,
  night,
}

class AppSettings {
  const AppSettings({
    this.language = AppLanguage.arabic,
    this.distanceUnit = DistanceUnit.nautical,
    this.coordinateFormat = CoordinateFormat.degreesDecimalMinutes,
    this.brightnessMode = BrightnessMode.system,
  });

  final AppLanguage language;
  final DistanceUnit distanceUnit;
  final CoordinateFormat coordinateFormat;
  final BrightnessMode brightnessMode;

  AppSettings copyWith({
    AppLanguage? language,
    DistanceUnit? distanceUnit,
    CoordinateFormat? coordinateFormat,
    BrightnessMode? brightnessMode,
  }) {
    return AppSettings(
      language: language ?? this.language,
      distanceUnit: distanceUnit ?? this.distanceUnit,
      coordinateFormat: coordinateFormat ?? this.coordinateFormat,
      brightnessMode: brightnessMode ?? this.brightnessMode,
    );
  }

  Map<String, Object> toJson() => {
        'language': language.name,
        'distanceUnit': distanceUnit.name,
        'coordinateFormat': coordinateFormat.name,
        'brightnessMode': brightnessMode.name,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    return AppSettings(
      language: _enumValue(AppLanguage.values, json['language'], AppLanguage.arabic),
      distanceUnit: _enumValue(
        DistanceUnit.values,
        json['distanceUnit'],
        DistanceUnit.nautical,
      ),
      coordinateFormat: _enumValue(
        CoordinateFormat.values,
        json['coordinateFormat'],
        CoordinateFormat.degreesDecimalMinutes,
      ),
      brightnessMode: _enumValue(
        BrightnessMode.values,
        json['brightnessMode'],
        BrightnessMode.system,
      ),
    );
  }
}

T _enumValue<T extends Enum>(List<T> values, Object? raw, T fallback) {
  for (final value in values) {
    if (value.name == raw) return value;
  }
  return fallback;
}

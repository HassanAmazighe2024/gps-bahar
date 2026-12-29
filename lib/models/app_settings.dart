import '../utils/coordinate_formatter.dart';
import '../utils/distance_formatter.dart';

enum BrightnessMode {
  system,
  daylight,
  standard,
  night,
}

class AppSettings {
  const AppSettings({
    this.distanceUnit = DistanceUnit.nautical,
    this.coordinateFormat = CoordinateFormat.degreesDecimalMinutes,
    this.brightnessMode = BrightnessMode.system,
  });

  final DistanceUnit distanceUnit;
  final CoordinateFormat coordinateFormat;
  final BrightnessMode brightnessMode;

  AppSettings copyWith({
    DistanceUnit? distanceUnit,
    CoordinateFormat? coordinateFormat,
    BrightnessMode? brightnessMode,
  }) {
    return AppSettings(
      distanceUnit: distanceUnit ?? this.distanceUnit,
      coordinateFormat: coordinateFormat ?? this.coordinateFormat,
      brightnessMode: brightnessMode ?? this.brightnessMode,
    );
  }

  Map<String, Object> toJson() => {
        'distanceUnit': distanceUnit.name,
        'coordinateFormat': coordinateFormat.name,
        'brightnessMode': brightnessMode.name,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    return AppSettings(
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

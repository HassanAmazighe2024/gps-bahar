import 'mark_type.dart';
import '../utils/coordinate_formatter.dart';
import '../utils/distance_formatter.dart';

enum AppLanguage { arabic, english }

enum BrightnessMode {
  system,
  daylight,
  standard,
  night,
}

enum CompassStyle { numbers, letters, marine }

class AppSettings {
  static const List<String> availableCompassFields = [
    'السرعة',
    'المسافة',
    'الاتجاه',
    'الوقت',
    'الموقع',
    'وقت الوصول',
    'الارتفاع',
    'الوجهة',
  ];

  static const List<String> defaultCompassFields = [
    'السرعة',
    'المسافة',
    'الموقع',
    'وقت الوصول',
  ];

  const AppSettings({
    this.language = AppLanguage.arabic,
    this.distanceUnit = DistanceUnit.nautical,
    this.coordinateFormat = CoordinateFormat.degreesDecimalMinutes,
    this.brightnessMode = BrightnessMode.system,
    this.compassStyle = CompassStyle.numbers,
    this.compassFields = defaultCompassFields,
    this.lastMarkType,
  });

  final AppLanguage language;
  final DistanceUnit distanceUnit;
  final CoordinateFormat coordinateFormat;
  final BrightnessMode brightnessMode;
  final CompassStyle compassStyle;
  final List<String> compassFields;
  final MarkType? lastMarkType;

  AppSettings copyWith({
    AppLanguage? language,
    DistanceUnit? distanceUnit,
    CoordinateFormat? coordinateFormat,
    BrightnessMode? brightnessMode,
    CompassStyle? compassStyle,
    List<String>? compassFields,
    MarkType? lastMarkType,
  }) {
    return AppSettings(
      language: language ?? this.language,
      distanceUnit: distanceUnit ?? this.distanceUnit,
      coordinateFormat: coordinateFormat ?? this.coordinateFormat,
      brightnessMode: brightnessMode ?? this.brightnessMode,
      compassStyle: compassStyle ?? this.compassStyle,
      compassFields: compassFields == null
          ? this.compassFields
          : _validatedCompassFields(compassFields, this.compassFields),
      lastMarkType: lastMarkType ?? this.lastMarkType,
    );
  }

  Map<String, Object?> toJson() => {
        'language': language.name,
        'distanceUnit': distanceUnit.name,
        'coordinateFormat': coordinateFormat.name,
        'brightnessMode': brightnessMode.name,
        'compassStyle': compassStyle.name,
        'compassFields': compassFields,
        'lastMarkType': lastMarkType?.name,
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
      compassStyle: _enumValue(
        CompassStyle.values,
        json['compassStyle'],
        CompassStyle.numbers,
      ),
      compassFields: _validatedCompassFields(
        json['compassFields'],
        AppSettings.defaultCompassFields,
      ),
      lastMarkType: markTypeFromJson(json['lastMarkType']),
    );
  }
}

List<String> _validatedCompassFields(
  Object? raw,
  List<String> fallback,
) {
  if (raw is! List || raw.length != 4) {
    return List<String>.unmodifiable(fallback);
  }

  final fields = <String>[];
  for (final value in raw) {
    if (value is! String ||
        !AppSettings.availableCompassFields.contains(value)) {
      return List<String>.unmodifiable(fallback);
    }
    fields.add(value);
  }

  return List<String>.unmodifiable(fields);
}

T _enumValue<T extends Enum>(List<T> values, Object? raw, T fallback) {
  for (final value in values) {
    if (value.name == raw) return value;
  }
  return fallback;
}

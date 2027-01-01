enum CoordinateFormat {
  decimalDegrees,
  degreesDecimalMinutes,
  degreesMinutesSeconds,
}

/// Formats a geographic coordinate using Western digits in every language.
///
/// The default nautical format is DD° MM.MMM′.
String formatCoordinate(
  double value, {
  required bool latitude,
  CoordinateFormat format = CoordinateFormat.degreesDecimalMinutes,
}) {
  final limit = latitude ? 90.0 : 180.0;
  if (!value.isFinite || value.abs() > limit) return '—';

  final hemisphere = latitude
      ? (value < 0 ? 'S' : 'N')
      : (value < 0 ? 'W' : 'E');
  final absolute = value.abs();

  switch (format) {
    case CoordinateFormat.decimalDegrees:
      final digits = absolute.toStringAsFixed(5);
      return '$digits° $hemisphere';

    case CoordinateFormat.degreesDecimalMinutes:
      var degrees = absolute.floor();
      var thousandthsOfMinute =
          ((absolute - degrees) * 60 * 1000).round();

      if (thousandthsOfMinute >= 60000) {
        degrees++;
        thousandthsOfMinute = 0;
      }

      final wholeMinutes =
          (thousandthsOfMinute ~/ 1000).toString().padLeft(2, '0');
      final fraction =
          (thousandthsOfMinute % 1000).toString().padLeft(3, '0');
      final degreeText = degrees.toString().padLeft(latitude ? 2 : 3, '0');
      return "$degreeText° $wholeMinutes.$fraction′ $hemisphere";

    case CoordinateFormat.degreesMinutesSeconds:
      var degrees = absolute.floor();
      var totalTenthsOfSeconds =
          ((absolute - degrees) * 3600 * 10).round();
      var wholeMinutes = totalTenthsOfSeconds ~/ 600;
      var tenthsOfSeconds = totalTenthsOfSeconds % 600;

      if (wholeMinutes >= 60) {
        degrees++;
        wholeMinutes = 0;
        tenthsOfSeconds = 0;
      }

      final minutesText = wholeMinutes.toString().padLeft(2, '0');
      final secondsText =
          (tenthsOfSeconds / 10).toStringAsFixed(1).padLeft(4, '0');
      final degreeText = degrees.toString().padLeft(latitude ? 2 : 3, '0');
      return '$degreeText° $minutesText′ $secondsText″ $hemisphere';
  }

}


/// Parses a coordinate entered in any of the formats supported by settings.
///
/// Hemisphere letters determine the sign when present. Signed decimal values
/// without a hemisphere remain supported for compatibility with older input.
double? parseCoordinate(
  String input, {
  required bool latitude,
}) {
  final text = input
      .trim()
      .replaceAll(',', '.')
      .replaceAll('−', '-')
      .toUpperCase();
  if (text.isEmpty) return null;

  late String degreesText;
  String? hemisphere;
  var minutes = 0.0;
  var seconds = 0.0;

  final dmsMatch = RegExp(
    r"""^([+-]?\d{1,3})\s*[°º]\s*(\d{1,2})\s*[′’']\s*(\d+(?:\.\d+)?)\s*(?:[″"])?\s*([NSEW])?$""",
  ).firstMatch(text);
  final dmMatch = dmsMatch == null
      ? RegExp(
          r"""^([+-]?\d{1,3})\s*[°º]\s*(\d+(?:\.\d+)?)\s*[′’']\s*([NSEW])?$""",
        ).firstMatch(text)
      : null;
  final decimalMatch = dmsMatch == null && dmMatch == null
      ? RegExp(
          r"""^([+-]?\d+(?:\.\d+)?)\s*(?:[°º])?\s*([NSEW])?$""",
        ).firstMatch(text)
      : null;

  if (dmsMatch != null) {
    degreesText = dmsMatch.group(1)!;
    minutes = double.tryParse(dmsMatch.group(2)!) ?? double.nan;
    seconds = double.tryParse(dmsMatch.group(3)!) ?? double.nan;
    hemisphere = dmsMatch.group(4);
  } else if (dmMatch != null) {
    degreesText = dmMatch.group(1)!;
    minutes = double.tryParse(dmMatch.group(2)!) ?? double.nan;
    hemisphere = dmMatch.group(3);
  } else if (decimalMatch != null) {
    degreesText = decimalMatch.group(1)!;
    hemisphere = decimalMatch.group(2);
  } else {
    return null;
  }

  final degrees = double.tryParse(degreesText);
  if (degrees == null ||
      !degrees.isFinite ||
      !minutes.isFinite ||
      !seconds.isFinite ||
      minutes < 0 ||
      minutes >= 60 ||
      seconds < 0 ||
      seconds >= 60) {
    return null;
  }

  if (hemisphere != null) {
    final validHemisphere = latitude
        ? hemisphere == 'N' || hemisphere == 'S'
        : hemisphere == 'E' || hemisphere == 'W';
    if (!validHemisphere) return null;

    final hasExplicitSign =
        degreesText.startsWith('-') || degreesText.startsWith('+');
    final hemisphereIsNegative =
        hemisphere == 'S' || hemisphere == 'W';
    if (hasExplicitSign &&
        degrees.isNegative != hemisphereIsNegative) {
      return null;
    }
  }

  final magnitude =
      degrees.abs() + minutes / 60 + seconds / 3600;
  final limit = latitude ? 90.0 : 180.0;
  if (magnitude > limit) return null;

  final isNegative = hemisphere == null
      ? degrees.isNegative
      : hemisphere == 'S' || hemisphere == 'W';
  return isNegative ? -magnitude : magnitude;
}

/// Backwards-compatible helper for existing callers that use DD° MM.MMM′.
String formatCoordinateDdmm(
  double value, {
  required bool latitude,
}) {
  return formatCoordinate(
    value,
    latitude: latitude,
    format: CoordinateFormat.degreesDecimalMinutes,
  );
}

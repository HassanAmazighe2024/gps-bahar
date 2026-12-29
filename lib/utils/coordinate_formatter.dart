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

  return '—';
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

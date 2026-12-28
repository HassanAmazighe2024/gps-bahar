/// Formats latitude/longitude as degrees and decimal minutes.
///
/// Latitude uses two degree digits; longitude uses three.
/// Example: 23°42.816' N, 015°56.130' W.
String formatCoordinateDdmm(
  double value, {
  required bool latitude,
}) {
  final limit = latitude ? 90.0 : 180.0;
  if (!value.isFinite || value.abs() > limit) return '—';

  final absolute = value.abs();
  var degrees = absolute.floor();
  var thousandthsOfMinute =
      ((absolute - degrees) * 60 * 1000).round();

  // Carry a rounded 60.000 minutes into the degrees.
  if (thousandthsOfMinute >= 60000) {
    degrees++;
    thousandthsOfMinute = 0;
  }

  final wholeMinutes =
      (thousandthsOfMinute ~/ 1000).toString().padLeft(2, '0');
  final fraction =
      (thousandthsOfMinute % 1000).toString().padLeft(3, '0');
  final degreeText = degrees.toString().padLeft(latitude ? 2 : 3, '0');
  final hemisphere = latitude
      ? (value < 0 ? 'S' : 'N')
      : (value < 0 ? 'W' : 'E');

  return "$degreeText°$wholeMinutes.$fraction' $hemisphere";
}

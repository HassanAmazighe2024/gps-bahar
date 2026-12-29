enum DistanceUnit {
  kilometres,
  nautical,
  internationalMiles,
}

/// Exact international conversion factors.
const double metresPerKilometre = 1000;
const double metresPerNauticalMile = 1852;
const double metresPerInternationalMile = 1609.344;

/// Distances below this threshold are always displayed in metres.
const double shortDistanceThresholdMetres = 1000;

/// Formats a distance received in metres without changing the stored value.
///
/// Short distances are always shown in metres. At 1 km and above, the
/// selected long-distance unit is used.
String formatDistance(
  double metres, {
  required DistanceUnit unit,
}) {
  if (!metres.isFinite || metres < 0) return '—';

  if (metres < shortDistanceThresholdMetres) {
    return '${metres.round()} m';
  }

  switch (unit) {
    case DistanceUnit.kilometres:
      return '${(metres / metresPerKilometre).toStringAsFixed(2)} km';
    case DistanceUnit.nautical:
      return '${(metres / metresPerNauticalMile).toStringAsFixed(2)} NM';
    case DistanceUnit.internationalMiles:
      return '${(metres / metresPerInternationalMile).toStringAsFixed(2)} mi';
  }
}

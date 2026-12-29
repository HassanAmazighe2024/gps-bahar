enum DistanceUnit {
  kilometres,
  nautical,
}

/// One nautical mile equals exactly ten cables (1,852 metres).
const double metresPerNauticalMile = 1852;
const double metresPerCable = 185.2;

/// Formats a distance received in metres without changing the stored value.
String formatDistance(
  double metres, {
  required DistanceUnit unit,
}) {
  if (!metres.isFinite || metres < 0) return '—';

  switch (unit) {
    case DistanceUnit.kilometres:
      return '${(metres / 1000).toStringAsFixed(2)} km';
    case DistanceUnit.nautical:
      if (metres == 0) return '0 Cable';

      final totalCables = metres / metresPerCable;
      if (totalCables < 10) {
        final cableText = totalCables.toStringAsFixed(1);
        final displayCable = cableText.endsWith('.0')
            ? cableText.substring(0, cableText.length - 2)
            : cableText;
        return '$displayCable Cable';
      }

      var nauticalMiles = (totalCables / 10).floor();
      var remainingCables = (totalCables - nauticalMiles * 10).round();

      if (remainingCables == 10) {
        nauticalMiles++;
        remainingCables = 0;
      }

      if (remainingCables == 0) return '$nauticalMiles NM';
      return '$nauticalMiles NM $remainingCables Cable';
  }
}

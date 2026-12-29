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
      final tenthsOfCable = (metres / metresPerCable * 10).round();
      if (tenthsOfCable == 0) return '0 Cable';

      final nauticalMiles = tenthsOfCable ~/ 100;
      final remainingTenths = tenthsOfCable % 100;

      if (nauticalMiles == 0) {
        final cableValue = remainingTenths / 10;
        final cableText = cableValue.toStringAsFixed(1);
        final displayCable = cableText.endsWith('.0')
            ? cableText.substring(0, cableText.length - 2)
            : cableText;
        return '$displayCable Cable';
      }

      if (remainingTenths == 0) return '$nauticalMiles NM';
      final remainingCableValue = remainingTenths / 10;
      final remainingCableText = remainingCableValue.toStringAsFixed(1);
      final displayCable = remainingCableText.endsWith('.0')
          ? remainingCableText.substring(0, remainingCableText.length - 2)
          : remainingCableText;
      return '$nauticalMiles NM $displayCable Cable';
  }

  return '—';
}

/// Pure presentation helpers for navigation time values.
///
/// The caller owns GPS state and supplies the current measurements. Speeds are
/// in kilometres per hour and distances are in metres.
class NavigationUtils {
  const NavigationUtils._();

  /// Formats the phone's local clock as HH:mm.
  static String formatPhoneTime(DateTime now) {
    final hours = now.hour.toString().padLeft(2, '0');
    final minutes = now.minute.toString().padLeft(2, '0');
    return '$hours:$minutes';
  }

  /// Formats the remaining travel duration as HH:mm or minutes.
  ///
  /// Returns an em dash when there is no destination or the measurements are
  /// not suitable for estimating a remaining duration.
  static String formatRemainingDuration({
    required bool hasDestination,
    required double speedKmh,
    required double distanceMeters,
  }) {
    if (!hasDestination ||
        !speedKmh.isFinite ||
        speedKmh <= 0.5 ||
        !distanceMeters.isFinite ||
        distanceMeters <= 0) {
      return '—';
    }

    final seconds = distanceMeters / (speedKmh / 3.6);
    if (!seconds.isFinite || seconds < 0) return '—';

    final duration = Duration(seconds: seconds.round());
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);

    return hours > 0
        ? '${hours.toString().padLeft(2, '0')}:'
            '${minutes.toString().padLeft(2, '0')}'
        : '${duration.inMinutes} min';
  }

  /// Formats the estimated local arrival clock time.
  ///
  /// [now] must be the phone's local time, not a timestamp from GPS.
  static String formatArrivalTime({
    required bool hasDestination,
    required double speedKmh,
    required double distanceMeters,
    required DateTime now,
  }) {
    if (!hasDestination ||
        !speedKmh.isFinite ||
        speedKmh <= 0.5 ||
        !distanceMeters.isFinite ||
        distanceMeters <= 0) {
      return '—';
    }

    final seconds = distanceMeters / (speedKmh / 3.6);
    if (!seconds.isFinite || seconds < 0) return '—';

    final arrival = now.add(Duration(seconds: seconds.round()));
    final hours = arrival.hour.toString().padLeft(2, '0');
    final minutes = arrival.minute.toString().padLeft(2, '0');
    return '$hours:$minutes';
  }
}

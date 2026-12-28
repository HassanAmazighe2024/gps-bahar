import 'package:flutter_test/flutter_test.dart';
import 'package:gps_bahar/utils/navigation_utils.dart';

void main() {
  group('NavigationUtils.formatPhoneTime', () {
    test('pads single-digit hours and minutes', () {
      final result = NavigationUtils.formatPhoneTime(
        DateTime(2026, 12, 28, 9, 7),
      );

      expect(result, '09:07');
    });
  });

  group('NavigationUtils.formatRemainingDuration', () {
    test('formats durations below one hour in minutes', () {
      final result = NavigationUtils.formatRemainingDuration(
        hasDestination: true,
        speedKmh: 36,
        distanceMeters: 18000,
      );

      expect(result, '30 min');
    });

    test('formats durations of one hour or more as HH:mm', () {
      final result = NavigationUtils.formatRemainingDuration(
        hasDestination: true,
        speedKmh: 36,
        distanceMeters: 36000,
      );

      expect(result, '01:00');
    });

    test('returns unavailable for missing destination or invalid readings',
        () {
      expect(
        NavigationUtils.formatRemainingDuration(
          hasDestination: false,
          speedKmh: 36,
          distanceMeters: 18000,
        ),
        '—',
      );
      expect(
        NavigationUtils.formatRemainingDuration(
          hasDestination: true,
          speedKmh: double.nan,
          distanceMeters: 18000,
        ),
        '—',
      );
      expect(
        NavigationUtils.formatRemainingDuration(
          hasDestination: true,
          speedKmh: 36,
          distanceMeters: double.infinity,
        ),
        '—',
      );
    });
  });

  group('NavigationUtils.formatArrivalTime', () {
    test('uses the supplied phone time and handles midnight rollover', () {
      final result = NavigationUtils.formatArrivalTime(
        hasDestination: true,
        speedKmh: 36,
        distanceMeters: 36000,
        now: DateTime(2026, 12, 28, 23, 30),
      );

      expect(result, '00:30');
    });

    test('returns unavailable when speed or distance is unusable', () {
      expect(
        NavigationUtils.formatArrivalTime(
          hasDestination: true,
          speedKmh: 0,
          distanceMeters: 18000,
          now: DateTime(2026, 12, 28, 12),
        ),
        '—',
      );
      expect(
        NavigationUtils.formatArrivalTime(
          hasDestination: true,
          speedKmh: 36,
          distanceMeters: 0,
          now: DateTime(2026, 12, 28, 12),
        ),
        '—',
      );
    });
  });
}

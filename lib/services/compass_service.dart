import 'package:geomag/geomag.dart';
import 'package:heading_sensor/heading_sensor.dart';

/// Provides the phone's compass heading and magnetic-declination correction.
///
/// The heading stream returns true-north headings when a valid GPS position
/// supplies a WMM2025 declination. Until then, readings remain magnetic.
class CompassService {
  CompassService() : _geoMag = GeoMag();

  final GeoMag _geoMag;

  Future<bool> isAvailable() => HeadingSensor.isAvailable();

  double magneticDeclination({
    required double latitude,
    required double longitude,
    DateTime? date,
  }) {
    return _geoMag
        .calculate(latitude, longitude, 0, date ?? DateTime.now())
        .dec;
  }

  Stream<double> getHeadingStream({
    required double? Function() declinationProvider,
  }) {
    return HeadingSensor.events(
      rate: SensorRate.ui,
      smoothing: const HeadingSmoothing.native(0.15),
      useTrueNorth: true,
      declinationProvider: (_) => declinationProvider(),
    )
        .where(
          (event) =>
              event.heading.isFinite &&
              event.accuracy != HeadingAccuracy.unreliable,
        )
        .map((event) => event.heading % 360);
  }
}

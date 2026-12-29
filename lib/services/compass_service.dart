import 'package:true_compass/true_compass.dart';

/// One phone-heading sample and the north reference used for that sample.
class CompassReading {
  const CompassReading({
    required this.heading,
    required this.isTrueNorth,
  });

  final double heading;
  final bool isTrueNorth;
}

/// Owns the phone compass stream and updates its WMM2025 location.
///
/// The package reports magnetic north until a GPS location is supplied, then
/// reports true north using its offline WMM2025 model.
class CompassService {
  CompassService()
      : _compass = TrueCompass(
          options: const CompassOptions(
            updateInterval: Duration(milliseconds: 50),
            smoothing: CompassSmoothing.lowPass(alpha: 0.25),
            compensateScreenOrientation: true,
          ),
        );

  final TrueCompass _compass;
  bool _hasLocation = false;

  Future<bool> isAvailable() async {
    return await _compass.checkAvailability() ==
        CompassAvailability.available;
  }

  void setLocation({
    required double latitude,
    required double longitude,
    double altitudeMeters = 0,
  }) {
    _hasLocation = true;
    _compass.setLocation(
      CompassLocation(
        latitude: latitude,
        longitude: longitude,
        altitudeMeters: altitudeMeters,
      ),
    );
  }

  Stream<CompassReading> getHeadingStream() {
    return _compass.headings
        .where((reading) => reading.accuracy != CompassAccuracy.unreliable)
        .map((reading) {
          final now = DateTime.now().toUtc();
          final modelIsValid = _hasLocation &&
              !now.isBefore(MagneticDeclination.validFrom) &&
              now.isBefore(MagneticDeclination.validUntil);
          final trueHeading =
              modelIsValid ? reading.trueHeading : null;
          return CompassReading(
            heading: trueHeading ?? reading.magneticHeading,
            isTrueNorth: trueHeading != null,
          );
        });
  }

  Future<void> dispose() => _compass.dispose();
}

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../services/gps_service.dart';
import '../services/satellite_service.dart';
import '../services/track_service.dart';

/// Owns the single live GPS stream and the navigation values derived from it.
///
/// HomePage remains responsible for presenting these values and for handling
/// UI-specific actions. The controller does not own waypoint persistence.
class HomeController extends ChangeNotifier {
  HomeController({required TrackService trackService})
      : _trackService = trackService {
    _satelliteService.satelliteCount.addListener(_onSatelliteCountChanged);
  }

  final TrackService _trackService;
  final GpsService _gpsService = const GpsService();
  final GpsSatelliteService _satelliteService = GpsSatelliteService();
  final ValueNotifier<LatLng?> _currentPositionNotifier =
      ValueNotifier<LatLng?>(null);
  final ValueNotifier<int> _liveRevision = ValueNotifier<int>(0);

  StreamSubscription<Position>? _positionSubscription;
  Timer? _gpsRetryTimer;
  bool _gpsStarting = false;
  bool _appIsActive = true;
  bool _disposed = false;
  int _gpsLifecycleGeneration = 0;

  LatLng? _currentPos;
  DateTime? _currentPosTimestamp;
  LatLng? _destinationPos;
  double? _targetBearing;
  String _gpsStatus = 'جارٍ طلب إذن الموقع';
  double _speed = 0;
  double? _gpsAccuracyMeters;
  double _heading = 0;
  double _distanceToDestination = 0;

  LatLng? get currentPos => _currentPos;
  DateTime? get currentPosTimestamp => _currentPosTimestamp;
  LatLng? get destinationPos => _destinationPos;
  double? get targetBearing => _targetBearing;
  String get gpsStatus => _gpsStatus;
  double get speed => _speed;
  double? get gpsAccuracyMeters => _gpsAccuracyMeters;
  double get heading => _heading;
  double get distanceToDestination => _distanceToDestination;
  bool get isAppActive => _appIsActive;
  ValueNotifier<LatLng?> get currentPositionNotifier => _currentPositionNotifier;
  ValueListenable<int> get liveRevision => _liveRevision;
  ValueListenable<int?> get satelliteCount => _satelliteService.satelliteCount;

  /// Starts the one GPS stream owned by this controller.
  void start() {
    if (_disposed) return;
    unawaited(_startGps());
  }

  /// Keeps the previous HomePage lifecycle policy while moving GPS ownership
  /// out of the widget State.
  void handleAppLifecycleState(AppLifecycleState state) {
    if (_disposed) return;
    if (state == AppLifecycleState.resumed) {
      _appIsActive = true;
      if (_positionSubscription == null) unawaited(_startGps());
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _appIsActive = false;
      unawaited(_stopGps());
    }
  }

  /// Changes the single GOTO destination and recalculates its live metrics.
  void setDestination(LatLng? destination, {bool notify = true}) {
    _destinationPos = destination;
    _refreshDestinationMetrics();
    if (notify) _notifyChanged();
  }

  void _refreshDestinationMetrics() {
    final current = _currentPos;
    final destination = _destinationPos;
    if (current == null || destination == null) {
      _targetBearing = null;
      _distanceToDestination = 0;
      return;
    }
    _targetBearing = _gpsService.bearingBetween(
      startLatitude: current.latitude,
      startLongitude: current.longitude,
      endLatitude: destination.latitude,
      endLongitude: destination.longitude,
    );
    _distanceToDestination = _gpsService.distanceBetween(
      startLatitude: current.latitude,
      startLongitude: current.longitude,
      endLatitude: destination.latitude,
      endLongitude: destination.longitude,
    );
  }

  void _onSatelliteCountChanged() => _notifyChanged();

  void _notifyLiveDataChanged() {
    if (_disposed) return;
    _liveRevision.value++;
  }

  void _notifyChanged() {
    if (_disposed) return;
    _liveRevision.value++;
    notifyListeners();
  }

  Future<void> _stopGps() async {
    _gpsLifecycleGeneration++;
    _gpsRetryTimer?.cancel();
    _gpsRetryTimer = null;
    _gpsStarting = false;
    final subscription = _positionSubscription;
    _positionSubscription = null;
    unawaited(_satelliteService.stop());
    _gpsAccuracyMeters = null;
    _notifyChanged();
    await subscription?.cancel();
    await _trackService.flush();
  }

  bool _isGpsStartCurrent(int generation) =>
      !_disposed && _appIsActive && generation == _gpsLifecycleGeneration;

  void _scheduleGpsRetry() {
    _gpsRetryTimer?.cancel();
    if (_disposed || !_appIsActive) return;
    _gpsRetryTimer = Timer(const Duration(seconds: 3), () {
      _gpsRetryTimer = null;
      if (!_disposed &&
          _appIsActive &&
          !_gpsStarting &&
          _positionSubscription == null) {
        unawaited(_startGps());
      }
    });
  }

  Future<void> _startGps() async {
    if (_disposed ||
        !_appIsActive ||
        _gpsStarting ||
        _positionSubscription != null) {
      return;
    }
    _gpsStarting = true;
    final generation = _gpsLifecycleGeneration;
    try {
      var permission = await _gpsService.checkPermission();
      if (!_isGpsStartCurrent(generation)) return;
      if (permission == LocationPermission.denied) {
        permission = await _gpsService.requestPermission();
      }
      if (!_isGpsStartCurrent(generation)) return;

      if (permission == LocationPermission.denied) {
        unawaited(_satelliteService.stop());
        _gpsAccuracyMeters = null;
        _gpsStatus = 'إذن الموقع مرفوض';
        _notifyChanged();
        return;
      }
      if (permission == LocationPermission.deniedForever) {
        unawaited(_satelliteService.stop());
        _gpsAccuracyMeters = null;
        _gpsStatus = 'فعّل إذن الموقع من إعدادات التطبيق';
        _notifyChanged();
        return;
      }

      final serviceEnabled = await _gpsService.isLocationServiceEnabled();
      if (!_isGpsStartCurrent(generation)) return;
      if (!serviceEnabled) {
        unawaited(_satelliteService.stop());
        _gpsAccuracyMeters = null;
        _gpsStatus = 'شغّل GPS من إعدادات الهاتف';
        _notifyChanged();
        return;
      }

      unawaited(_satelliteService.start());
      _gpsStatus = 'في انتظار إشارة GPS';
      _notifyChanged();
      _positionSubscription = _gpsService.getPositionStream().listen(
        (Position position) {
          if (!_isGpsStartCurrent(generation)) return;
          if (!position.latitude.isFinite ||
              !position.longitude.isFinite ||
              position.latitude < -90 ||
              position.latitude > 90 ||
              position.longitude < -180 ||
              position.longitude > 180) {
            return;
          }

          final nextPosition = LatLng(position.latitude, position.longitude);
          _currentPositionNotifier.value = nextPosition;
          _currentPos = nextPosition;
          _currentPosTimestamp = position.timestamp;
          _gpsAccuracyMeters =
              position.accuracy.isFinite && position.accuracy >= 0
                  ? position.accuracy
                  : null;
          _gpsStatus = 'GPS متصل';
          _speed = position.speed.isFinite && position.speed > 0
              ? position.speed * 3.6
              : 0;

          // GPS heading is Course Over Ground (COG), not vessel bow heading.
          // Keep the last valid moving course during stops or short dropouts.
          if (position.speed.isFinite &&
              // A 0.3 m/s threshold supports slow vessel movement
              // (~0.58 kn) while avoiding heading updates when nearly stopped.
              position.speed >= 0.3 &&
              position.heading.isFinite &&
              position.heading >= 0 &&
              position.heading < 360) {
            _heading = position.heading;
          }

          _refreshDestinationMetrics();
          _notifyLiveDataChanged();
          unawaited(_recordTrackPosition(position));
        },
        cancelOnError: true,
        onError: (Object error, StackTrace stackTrace) {
          debugPrint('GPS position stream error: $error');
          if (!_isGpsStartCurrent(generation)) return;
          _positionSubscription = null;
          unawaited(_satelliteService.stop());
          _gpsAccuracyMeters = null;
          _gpsStatus = 'خطأ في استقبال GPS؛ جارٍ إعادة الاتصال';
          _notifyChanged();
          _scheduleGpsRetry();
        },
        onDone: () {
          if (!_isGpsStartCurrent(generation)) return;
          _positionSubscription = null;
          unawaited(_satelliteService.stop());
          if (_appIsActive) {
            _gpsAccuracyMeters = null;
            _gpsStatus = 'انقطع تدفق GPS؛ جارٍ إعادة الاتصال';
            _notifyChanged();
          }
          _scheduleGpsRetry();
        },
      );
    } catch (error, stackTrace) {
      debugPrint('Unable to start GPS position stream: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (_isGpsStartCurrent(generation)) {
        _gpsStatus = 'تعذر تشغيل GPS';
        _notifyChanged();
      }
    } finally {
      _gpsStarting = false;
      if (!_disposed &&
          _appIsActive &&
          generation != _gpsLifecycleGeneration &&
          _positionSubscription == null) {
        unawaited(_startGps());
      }
    }
  }

  Future<void> onGpsStatusTap() async {
    final permission = await _gpsService.checkPermission();
    if (_disposed) return;
    if (permission == LocationPermission.deniedForever) {
      await _gpsService.openAppSettings();
      return;
    }
    final enabled = await _gpsService.isLocationServiceEnabled();
    if (_disposed) return;
    if (!enabled) {
      await _gpsService.openLocationSettings();
      return;
    }
    await _startGps();
  }

  Future<void> _recordTrackPosition(Position position) async {
    try {
      await _trackService.recordPosition(
        latitude: position.latitude,
        longitude: position.longitude,
        recordedAt: position.timestamp,
        accuracyMeters: position.accuracy,
      );
    } catch (error, stackTrace) {
      debugPrint('Unable to append GPS point to active track: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _gpsLifecycleGeneration++;
    _gpsRetryTimer?.cancel();
    _gpsRetryTimer = null;
    _satelliteService.satelliteCount.removeListener(_onSatelliteCountChanged);
    final subscription = _positionSubscription;
    _positionSubscription = null;
    if (subscription != null) unawaited(subscription.cancel());
    _satelliteService.dispose();
    _currentPositionNotifier.dispose();
    _liveRevision.dispose();
    super.dispose();
  }
}

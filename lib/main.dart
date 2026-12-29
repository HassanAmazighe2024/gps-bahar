import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'pages/compass_page.dart';
import 'pages/general_page.dart';
import 'pages/locations_page.dart';
import 'pages/map_page.dart';
import 'services/compass_service.dart';
import 'services/gps_service.dart';
import 'utils/coordinate_formatter.dart';
import 'utils/navigation_utils.dart';

void main() {
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    debugPrint('GPS BAHAR Flutter error: ${details.exceptionAsString()}');
    if (details.stack != null) debugPrintStack(stackTrace: details.stack);
  };
  PlatformDispatcher.instance.onError = (error, stackTrace) {
    debugPrint('GPS BAHAR platform error: $error');
    debugPrintStack(stackTrace: stackTrace);
    return false;
  };
  runApp(const GpsBaharApp());
}

class GpsBaharApp extends StatelessWidget {
  const GpsBaharApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'GPS Bahar',
      theme: ThemeData(primarySwatch: Colors.teal, useMaterial3: true),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  final MapController mapController = MapController();
  final GpsService _gpsService = const GpsService();
  final CompassService _compassService = CompassService();
  StreamSubscription<Position>? _positionSubscription;
  StreamSubscription<double>? _compassSubscription;
  Future<void> _compassStopFuture = Future<void>.value();
  bool _compassStarting = false;
  int _compassLifecycleGeneration = 0;
  double? _deviceHeading;
  double? _magneticDeclination;
  double? _targetBearing;
  bool _gpsStarting = false;
  bool _appIsActive = true;
  int _gpsLifecycleGeneration = 0;
  String _gpsStatus = 'جارٍ طلب إذن الموقع';
  LatLng? currentPos;
  LatLng? destinationPos;
  List<Marker> points = [];
  double speed = 0;
  double heading = 0;
  double distanceToDestination = 0;
  bool _showCompass = true;
  Timer? _arrivalTimeRefreshTimer;

  final List<String> _fields = ['السرعة', 'المسافة', 'الموقع', 'وقت الوصول'];
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _arrivalTimeRefreshTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) {
        if (mounted &&
            _appIsActive &&
            _showCompass &&
            (_fields.contains('وقت الوصول') || _fields.contains('الوقت'))) {
          setState(() {});
        }
      },
    );
    _startGps();
    _startCompassSensor();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _appIsActive = true;
      if (_positionSubscription == null) {
        unawaited(_startGps());
      }
      if (_showCompass && _compassSubscription == null) {
        unawaited(_startCompassSensor());
      }
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _appIsActive = false;
      unawaited(_stopGps());
      unawaited(_stopCompassSensor());
    }
  }

  Future<void> _stopCompassSensor() async {
    _compassLifecycleGeneration++;
    _compassStarting = false;
    final subscription = _compassSubscription;
    _compassSubscription = null;
    final previousStop = _compassStopFuture;
    final cancellation = subscription?.cancel() ?? Future<void>.value();
    _compassStopFuture = () async {
      await previousStop;
      await cancellation;
    }();
    await _compassStopFuture;
    if (mounted && _deviceHeading != null) {
      setState(() => _deviceHeading = null);
    }
  }

  bool _isCompassStartCurrent(int generation) {
    return mounted &&
        _appIsActive &&
        _showCompass &&
        generation == _compassLifecycleGeneration;
  }

  Future<void> _startCompassSensor() async {
    if (!mounted ||
        !_appIsActive ||
        !_showCompass ||
        _compassStarting ||
        _compassSubscription != null) {
      return;
    }
    _compassStarting = true;
    final generation = _compassLifecycleGeneration;
    try {
      await _compassStopFuture;
      if (!_isCompassStartCurrent(generation)) return;
      final available = await _compassService.isAvailable();
      if (!_isCompassStartCurrent(generation)) return;
      if (!available) {
        setState(() => _deviceHeading = null);
        return;
      }

      _compassSubscription = _compassService
          .getHeadingStream(
            declinationProvider: () => _magneticDeclination,
          )
          .listen(
        (value) {
          if (!_isCompassStartCurrent(generation)) return;
          setState(() => _deviceHeading = value);
        },
        onError: (Object error, StackTrace stackTrace) {
          debugPrint('Compass sensor stream error: $error');
          debugPrintStack(stackTrace: stackTrace);
          if (!_isCompassStartCurrent(generation)) return;
          _compassSubscription = null;
          setState(() => _deviceHeading = null);
        },
        onDone: () {
          if (!_isCompassStartCurrent(generation)) return;
          _compassSubscription = null;
          setState(() => _deviceHeading = null);
        },
        cancelOnError: true,
      );
    } catch (error, stackTrace) {
      debugPrint('Unable to start compass sensor: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (_isCompassStartCurrent(generation)) {
        setState(() => _deviceHeading = null);
      }
    } finally {
      if (generation == _compassLifecycleGeneration) {
        _compassStarting = false;
      } else if (mounted &&
          _appIsActive &&
          _showCompass &&
          _compassSubscription == null) {
        unawaited(_startCompassSensor());
      }
    }
  }

  bool _isGpsStartCurrent(int generation) {
    return mounted && _appIsActive && generation == _gpsLifecycleGeneration;
  }

  Future<void> _startGps() async {
    if (!mounted ||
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
        setState(() => _gpsStatus = 'إذن الموقع مرفوض');
        return;
      }
      if (permission == LocationPermission.deniedForever) {
        setState(() => _gpsStatus = 'فعّل إذن الموقع من إعدادات التطبيق');
        return;
      }

      final serviceEnabled = await _gpsService.isLocationServiceEnabled();
      if (!_isGpsStartCurrent(generation)) return;
      if (!serviceEnabled) {
        setState(() => _gpsStatus = 'شغّل GPS من إعدادات الهاتف');
        return;
      }

      setState(() => _gpsStatus = 'في انتظار إشارة GPS');
      _positionSubscription = _gpsService.getPositionStream().listen(
        (Position p) {
          if (!_isGpsStartCurrent(generation)) return;
          if (!p.latitude.isFinite ||
              !p.longitude.isFinite ||
              p.latitude < -90 ||
              p.latitude > 90 ||
              p.longitude < -180 ||
              p.longitude > 180) {
            return;
          }
          double? declination;
          try {
            declination = _compassService.magneticDeclination(
              latitude: p.latitude,
              longitude: p.longitude,
            );
          } catch (error, stackTrace) {
            debugPrint('Unable to calculate magnetic declination: $error');
            debugPrintStack(stackTrace: stackTrace);
          }
          final nextTargetBearing = destinationPos == null
              ? null
              : _gpsService.bearingBetween(
                  startLatitude: p.latitude,
                  startLongitude: p.longitude,
                  endLatitude: destinationPos!.latitude,
                  endLongitude: destinationPos!.longitude,
                );
          setState(() {
            currentPos = LatLng(p.latitude, p.longitude);
            _gpsStatus = 'GPS متصل';
            speed = p.speed.isFinite && p.speed > 0 ? p.speed * 3.6 : 0;
            if (p.heading.isFinite && p.heading >= 0) {
              heading = p.heading % 360;
            }
            _magneticDeclination = declination;
            _targetBearing =
                declination == null ? null : nextTargetBearing;
            if (destinationPos != null) {
              distanceToDestination = _gpsService.distanceBetween(
                startLatitude: p.latitude,
                startLongitude: p.longitude,
                endLatitude: destinationPos!.latitude,
                endLongitude: destinationPos!.longitude,
              );
            }
          });
        },
        cancelOnError: true,
        onError: (Object error, StackTrace stackTrace) {
          debugPrint('GPS position stream error: $error');
          if (!_isGpsStartCurrent(generation)) return;
          _positionSubscription = null;
          if (mounted) setState(() => _gpsStatus = 'خطأ في استقبال GPS');
        },
        onDone: () {
          if (!_isGpsStartCurrent(generation)) return;
          _positionSubscription = null;
          if (mounted && _appIsActive) {
            setState(() => _gpsStatus = 'انقطع تدفق GPS؛ اضغط لإعادة المحاولة');
          }
        },
      );
    } catch (error, stackTrace) {
      debugPrint('Unable to start GPS position stream: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (_isGpsStartCurrent(generation)) {
        if (mounted) setState(() => _gpsStatus = 'تعذر تشغيل GPS');
      }
    } finally {
      _gpsStarting = false;
      if (mounted &&
          _appIsActive &&
          generation != _gpsLifecycleGeneration &&
          _positionSubscription == null) {
        unawaited(_startGps());
      }
    }
  }

  Future<void> _onGpsStatusTap() async {
    final permission = await _gpsService.checkPermission();
    if (!mounted) return;
    if (permission == LocationPermission.deniedForever) {
      await _gpsService.openAppSettings();
      return;
    }
    final enabled = await _gpsService.isLocationServiceEnabled();
    if (!enabled) {
      await _gpsService.openLocationSettings();
      return;
    }
    await _startGps();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _arrivalTimeRefreshTimer?.cancel();
    _positionSubscription?.cancel();
    _positionSubscription = null;
    _compassSubscription?.cancel();
    _compassSubscription = null;
    mapController.dispose();
    super.dispose();
  }

  void _openMap() {
    setState(() {
      _showCompass = false;
    });
    unawaited(_stopCompassSensor());
  }

  void _openCompass() {
    setState(() => _showCompass = true);
    unawaited(_startCompassSensor());
  }

  void _addPoint() {
    if (currentPos == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('انتظر حتى يتم تحديد موقع GPS')),
      );
      return;
    }
    setState(() {
      points.add(
        Marker(
          point: currentPos!,
          width: 60,
          height: 60,
          child: const Icon(Icons.location_on, color: Colors.blue, size: 40),
        ),
      );
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم حفظ نقطة الصيد الحالية')),
    );
  }

  String _fieldValue(String field) {
    switch (field) {
      case 'السرعة':
        return '${(speed * 0.539957).toStringAsFixed(1)} kn';
      case 'المسافة':
        return destinationPos == null
            ? '—'
            : '${(distanceToDestination / 1852).toStringAsFixed(2)} nm';
      case 'الاتجاه':
        return currentPos == null ? '—' : '${heading.toStringAsFixed(0)}°';
      case 'الوقت':
        return NavigationUtils.formatPhoneTime(DateTime.now());
      case 'وقت الوصول':
        return NavigationUtils.formatArrivalTime(
          hasDestination: destinationPos != null,
          speedKmh: speed,
          distanceMeters: distanceToDestination,
          now: DateTime.now(),
        );
      case 'الموقع':
        if (currentPos == null) return '—';
        return '${formatCoordinateDdmm(currentPos!.latitude, latitude: true)}\n'
            '${formatCoordinateDdmm(currentPos!.longitude, latitude: false)}';
      case 'خط العرض':
        return currentPos == null
            ? '—'
            : currentPos!.latitude.toStringAsFixed(5);
      case 'خط الطول':
        return currentPos == null
            ? '—'
            : currentPos!.longitude.toStringAsFixed(5);
      case 'الارتفاع':
      case 'العمق':
        return '—';
      default:
        return '—';
    }
  }

  // The map's "الوقت" field displays the remaining journey duration.
  // The compass uses "الوقت" for the phone's local clock.
  String _mapFieldValue(String field) {
    if (field == 'الوقت') {
      return NavigationUtils.formatRemainingDuration(
        hasDestination: destinationPos != null,
        speedKmh: speed,
        distanceMeters: distanceToDestination,
      );
    }
    return _fieldValue(field);
  }

  void _setDestination(LatLng position) {
    final nextTargetBearing =
        currentPos == null || _magneticDeclination == null
            ? null
            : _gpsService.bearingBetween(
                startLatitude: currentPos!.latitude,
                startLongitude: currentPos!.longitude,
                endLatitude: position.latitude,
                endLongitude: position.longitude,
              );
    setState(() {
      destinationPos = position;
      _targetBearing = nextTargetBearing;
      if (currentPos != null) {
        distanceToDestination = _gpsService.distanceBetween(
          startLatitude: currentPos!.latitude,
          startLongitude: currentPos!.longitude,
          endLatitude: position.latitude,
          endLongitude: position.longitude,
        );
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم تحديد وجهة الوصول')),
    );
  }

  void _openGeneralPage() {
    unawaited(_stopCompassSensor());
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => GeneralPage(
              onOpenCompass: _openCompass,
              onOpenMap: _openMap,
            ),
          ),
        )
        .then((_) {
          if (mounted && _appIsActive && _showCompass) {
            unawaited(_startCompassSensor());
          }
        });
  }

  void _openLocationsPage() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const LocationsPage(),
      ),
    );
  }

  Widget _buildCompassBody() {
    return CompassPage(
      heading: heading,
      deviceHeading: _deviceHeading,
      targetBearing: _targetBearing,
      currentLatitude: currentPos?.latitude,
      currentLongitude: currentPos?.longitude,
      gpsStatus: _gpsStatus,
      fields: _fields,
      valueForField: _fieldValue,
      onFieldChanged: (index, value) =>
          setState(() => _fields[index] = value),
      onGpsStatusTap: _onGpsStatusTap,
      onPage: _openMap,
      onMenu: _openGeneralPage,
      onGoto: _openLocationsPage,
      onMark: _addPoint,
    );
  }

  Widget _buildMapBody() {
    return MapPage(
      mapController: mapController,
      currentPos: currentPos,
      destinationPos: destinationPos,
      points: points,
      heading: heading,
      valueForField: _mapFieldValue,
      onMapTap: _setDestination,
      onPage: _openCompass,
      onMenu: _openGeneralPage,
      onGoto: _openLocationsPage,
      onMark: _addPoint,
      onMyLocation: () {
        if (currentPos != null) {
          mapController.move(currentPos!, 13);
        } else {
          _onGpsStatusTap();
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF2F2F2),
      appBar: null,
      body: _showCompass ? _buildCompassBody() : _buildMapBody(),
      floatingActionButton: null,
    );
  }
}


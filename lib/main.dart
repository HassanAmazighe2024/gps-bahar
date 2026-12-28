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
import 'utils/coordinate_formatter.dart';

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
  StreamSubscription<Position>? _positionSubscription;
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
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _appIsActive = true;
      if (_positionSubscription == null) {
        unawaited(_startGps());
      }
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _appIsActive = false;
      unawaited(_stopGps());
    }
  }

  Future<void> _stopGps() async {
    _gpsLifecycleGeneration++;
    _gpsStarting = false;
    final subscription = _positionSubscription;
    _positionSubscription = null;
    await subscription?.cancel();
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
      var permission = await Geolocator.checkPermission();
      if (!_isGpsStartCurrent(generation)) return;
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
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

      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!_isGpsStartCurrent(generation)) return;
      if (!serviceEnabled) {
        setState(() => _gpsStatus = 'شغّل GPS من إعدادات الهاتف');
        return;
      }

      setState(() => _gpsStatus = 'في انتظار إشارة GPS');
      _positionSubscription = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.best,
          distanceFilter: 5,
        ),
      ).listen(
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
          setState(() {
            currentPos = LatLng(p.latitude, p.longitude);
            _gpsStatus = 'GPS متصل';
            speed = p.speed.isFinite && p.speed > 0 ? p.speed * 3.6 : 0;
            if (p.heading.isFinite && p.heading >= 0) {
              heading = p.heading % 360;
            }
            if (destinationPos != null) {
              distanceToDestination = Geolocator.distanceBetween(
                p.latitude,
                p.longitude,
                destinationPos!.latitude,
                destinationPos!.longitude,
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
    final permission = await Geolocator.checkPermission();
    if (!mounted) return;
    if (permission == LocationPermission.deniedForever) {
      await Geolocator.openAppSettings();
      return;
    }
    final enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) {
      await Geolocator.openLocationSettings();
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
    mapController.dispose();
    super.dispose();
  }

  void _openMap() {
    setState(() {
      _showCompass = false;
    });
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

  String _etaToDestination() {
    if (destinationPos == null || speed <= 0.5 || distanceToDestination <= 0) {
      return '—';
    }
    final seconds = distanceToDestination / (speed / 3.6);
    final duration = Duration(seconds: seconds.round());
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    return hours > 0
        ? '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}'
        : '${duration.inMinutes} min';
  }

  String _phoneTime() {
    final now = DateTime.now();
    return '${now.hour.toString().padLeft(2, '0')}:'
        '${now.minute.toString().padLeft(2, '0')}';
  }

  String _arrivalTime() {
    if (destinationPos == null ||
        !speed.isFinite ||
        speed <= 0.5 ||
        !distanceToDestination.isFinite ||
        distanceToDestination <= 0) {
      return '—';
    }

    final seconds = distanceToDestination / (speed / 3.6);
    if (!seconds.isFinite || seconds < 0) return '—';

    // DateTime.now() uses the phone's local clock, not a GPS timestamp.
    final arrival = DateTime.now().add(Duration(seconds: seconds.round()));
    final hours = arrival.hour.toString().padLeft(2, '0');
    final minutes = arrival.minute.toString().padLeft(2, '0');
    return '$hours:$minutes';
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
        return _phoneTime();
      case 'وقت الوصول':
        return _arrivalTime();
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
    if (field == 'الوقت') return _etaToDestination();
    return _fieldValue(field);
  }

  void _setDestination(LatLng position) {
    setState(() {
      destinationPos = position;
      if (currentPos != null) {
        distanceToDestination = Geolocator.distanceBetween(
          currentPos!.latitude,
          currentPos!.longitude,
          position.latitude,
          position.longitude,
        );
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم تحديد وجهة الوصول')),
    );
  }

  void _openGeneralPage() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GeneralPage(
          onOpenCompass: () {
            if (!mounted) return;
            setState(() => _showCompass = true);
          },
          onOpenMap: () {
            if (!mounted) return;
            setState(() => _showCompass = false);
          },
        ),
      ),
    );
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
      onPage: () => setState(() => _showCompass = true),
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


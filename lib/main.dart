import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'models/waypoint.dart';
import 'pages/compass_page.dart';
import 'pages/general_page.dart';
import 'pages/locations_page.dart';
import 'pages/map_page.dart';
import 'services/gps_service.dart';
import 'services/points_service.dart';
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
  final PointsService _pointsService = const PointsService();
  StreamSubscription<Position>? _positionSubscription;
  bool _gpsStarting = false;
  bool _appIsActive = true;
  int _gpsLifecycleGeneration = 0;
  String _gpsStatus = 'جارٍ طلب إذن الموقع';
  LatLng? currentPos;
  LatLng? destinationPos;
  List<Waypoint> waypoints = [];
  String? _selectedWaypointId;
  late Future<void> _waypointsReady;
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
    _waypointsReady = _loadWaypoints();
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
          setState(() {
            currentPos = LatLng(p.latitude, p.longitude);
            _gpsStatus = 'GPS متصل';
            speed = p.speed.isFinite && p.speed > 0 ? p.speed * 3.6 : 0;
            if (p.heading.isFinite && p.heading >= 0) {
              heading = p.heading % 360;
            }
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
    mapController.dispose();
    super.dispose();
  }

  void _openMap() {
    setState(() {
      _showCompass = false;
    });
  }

  Future<void> _loadWaypoints() async {
    try {
      final saved = await _pointsService.load();
      if (!mounted) return;

      Waypoint? selected;
      for (final waypoint in saved.waypoints) {
        if (waypoint.id == saved.selectedDestinationId) {
          selected = waypoint;
          break;
        }
      }

      setState(() {
        waypoints = List<Waypoint>.of(saved.waypoints);
        _selectedWaypointId = selected?.id;
        destinationPos = selected == null
            ? null
            : LatLng(selected.latitude, selected.longitude);
        if (currentPos != null && destinationPos != null) {
          distanceToDestination = _gpsService.distanceBetween(
            startLatitude: currentPos!.latitude,
            startLongitude: currentPos!.longitude,
            endLatitude: destinationPos!.latitude,
            endLongitude: destinationPos!.longitude,
          );
        } else {
          distanceToDestination = 0;
        }
      });

      if (saved.selectedDestinationId != null && selected == null) {
        await _pointsService.save(
          waypoints: saved.waypoints,
          selectedDestinationId: null,
        );
      }
    } catch (error, stackTrace) {
      debugPrint('Unable to load saved waypoints: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذّر تحميل المواقع المحفوظة')),
        );
      }
    }
  }

  Future<String?> _askWaypointName(LatLng position) async {
    var nextNameIndex = waypoints.length + 1;
    while (waypoints.any(
      (waypoint) => waypoint.name == 'نقطة $nextNameIndex',
    )) {
      nextNameIndex++;
    }
    final controller = TextEditingController(
      text: 'نقطة $nextNameIndex',
    );

    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        String? validationError;
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            title: const Text(
              'حفظ الموقع',
              textAlign: TextAlign.right,
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: controller,
                  autofocus: true,
                  maxLength: 35,
                  textDirection: TextDirection.rtl,
                  decoration: InputDecoration(
                    labelText: 'اسم الموقع',
                    errorText: validationError,
                    counterText: '',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF2F2F2),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: Text(
                    '${formatCoordinateDdmm(position.latitude, latitude: true)}\n'
                    '${formatCoordinateDdmm(position.longitude, latitude: false)}',
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF2F3A44),
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: () {
                  final name = controller.text.trim();
                  if (name.isEmpty) {
                    setDialogState(
                      () => validationError = 'اكتب اسماً للموقع',
                    );
                    return;
                  }
                  Navigator.of(dialogContext).pop(name);
                },
                child: const Text('حفظ'),
              ),
            ],
          ),
        );
      },
    );

    controller.dispose();
    return result;
  }

  Future<void> _saveWaypoint(LatLng position) async {
    await _waypointsReady;
    if (!mounted) return;
    final name = await _askWaypointName(position);
    if (name == null || !mounted) return;

    final waypoint = Waypoint(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: name,
      latitude: position.latitude,
      longitude: position.longitude,
    );
    final updatedWaypoints = List<Waypoint>.of(waypoints)..add(waypoint);

    try {
      await _pointsService.save(
        waypoints: updatedWaypoints,
        selectedDestinationId: _selectedWaypointId,
      );
      if (!mounted) return;
      setState(() => waypoints = updatedWaypoints);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم حفظ الموقع: $name')),
      );
    } catch (error, stackTrace) {
      debugPrint('Unable to save waypoint: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذّر حفظ الموقع في الهاتف')),
      );
    }
  }

  Future<void> _addPoint() async {
    final position = currentPos;
    if (position == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('انتظر حتى يتم تحديد موقع GPS')),
      );
      return;
    }
    await _saveWaypoint(position);
  }

  Future<void> _selectDestination(Waypoint waypoint) async {
    await _pointsService.save(
      waypoints: waypoints,
      selectedDestinationId: waypoint.id,
    );
    if (!mounted) return;

    final position = LatLng(waypoint.latitude, waypoint.longitude);
    setState(() {
      _selectedWaypointId = waypoint.id;
      destinationPos = position;
      distanceToDestination = currentPos == null
          ? 0
          : _gpsService.distanceBetween(
              startLatitude: currentPos!.latitude,
              startLongitude: currentPos!.longitude,
              endLatitude: position.latitude,
              endLongitude: position.longitude,
            );
    });
  }

  Future<void> _deleteWaypoint(Waypoint waypoint) async {
    final updatedWaypoints =
        waypoints.where((item) => item.id != waypoint.id).toList();
    final updatedDestinationId =
        _selectedWaypointId == waypoint.id ? null : _selectedWaypointId;

    await _pointsService.save(
      waypoints: updatedWaypoints,
      selectedDestinationId: updatedDestinationId,
    );
    if (!mounted) return;

    setState(() {
      waypoints = updatedWaypoints;
      _selectedWaypointId = updatedDestinationId;
      if (updatedDestinationId == null) {
        destinationPos = null;
        distanceToDestination = 0;
      }
    });
  }

  String _fieldValue(String field) {
    switch (field) {
      case 'السرعة':
        return '${(speed * 0.539957).toStringAsFixed(1)} kn';
      case 'المسافة':
        return destinationPos == null || currentPos == null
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

  void _openGeneralPage() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GeneralPage(
          onOpenWaypoints: _openLocationsPage,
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

  Future<void> _openLocationsPage() async {
    await _waypointsReady;
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LocationsPage(
          waypoints: List<Waypoint>.unmodifiable(waypoints),
          selectedWaypointId: _selectedWaypointId,
          onSelect: _selectDestination,
          onDelete: _deleteWaypoint,
        ),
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
      waypoints: waypoints,
      heading: heading,
      valueForField: _mapFieldValue,
      onMapLongPress: (position) => unawaited(_saveWaypoint(position)),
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

  void _handlePageSwipe(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (velocity.abs() < 250) return;

    final showCompass = velocity > 0;
    if (showCompass != _showCompass) {
      setState(() => _showCompass = showCompass);
    }
  }

  Widget _buildPageBody() {
    if (_showCompass) {
      return GestureDetector(
        onHorizontalDragEnd: _handlePageSwipe,
        child: _buildCompassBody(),
      );
    }

    return Stack(
      children: [
        _buildMapBody(),
        Positioned(
          left: 0,
          top: 100,
          bottom: 100,
          width: 22,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragEnd: _handlePageSwipe,
            child: const SizedBox.expand(),
          ),
        ),
        Positioned(
          right: 0,
          top: 100,
          bottom: 100,
          width: 22,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragEnd: _handlePageSwipe,
            child: const SizedBox.expand(),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF2F2F2),
      appBar: null,
      body: _buildPageBody(),
      floatingActionButton: null,
    );
  }
}


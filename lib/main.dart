import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:heading_sensor/heading_sensor.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'pages/compass_page.dart';
import 'pages/map_page.dart';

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
  StreamSubscription<HeadingEvent>? _headingSubscription;
  bool _gpsStarting = false;
  bool _appIsActive = true;
  int _gpsLifecycleGeneration = 0;
  String _gpsStatus = 'جارٍ طلب إذن الموقع';
  LatLng? currentPos;
  LatLng? startPos;
  LatLng? destinationPos;
  List<Marker> points = [];
  double speed = 0;
  double heading = 0;
  double compassHeading = 0;
  double _phoneHeading = 0;
  bool _phoneHeadingAvailable = false;
  bool _gpsCogAvailable = false;
  bool _useGpsCogForCompass = false;
  double distanceToStart = 0;
  double distanceToDestination = 0;
  bool _showCompass = true;
  bool _showGpsCard = false;

  final List<String> _fields = ['السرعة', 'المسافة', 'الوقت', 'الاتجاه'];
  final List<String> _options = [
    'السرعة',
    'المسافة',
    'الاتجاه',
    'الوقت',
    'خط العرض',
    'خط الطول',
    'الارتفاع',
    'العمق',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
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
      if (_headingSubscription == null) {
        unawaited(_startCompassSensor());
      }
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _appIsActive = false;
      unawaited(_stopGps());
      unawaited(_stopCompassSensor());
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
              _gpsCogAvailable = p.speed.isFinite &&
                  p.speed * 1.943844 > 1.0;
            } else {
              _gpsCogAvailable = false;
            }
            _selectCompassHeading();
            if (startPos != null) {
              distanceToStart = Geolocator.distanceBetween(
                p.latitude,
                p.longitude,
                startPos!.latitude,
                startPos!.longitude,
              );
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

  Future<void> _startCompassSensor() async {
    if (defaultTargetPlatform != TargetPlatform.android ||
        !mounted ||
        !_appIsActive ||
        _headingSubscription != null) {
      return;
    }
    try {
      if (!await HeadingSensor.isAvailable()) return;
      if (!mounted || !_appIsActive) return;
      _headingSubscription = HeadingSensor.events(
        rate: SensorRate.ui,
        smoothing: const HeadingSmoothing.native(0.15),
      ).listen(
        (event) {
          if (!mounted ||
              !event.heading.isFinite ||
              event.accuracy == HeadingAccuracy.unreliable) {
            return;
          }
          setState(() {
            _phoneHeading = event.heading % 360;
            _phoneHeadingAvailable = true;
            _selectCompassHeading();
          });
        },
        onError: (Object error) {
          debugPrint('Compass sensor stream error: $error');
          _headingSubscription = null;
        },
        onDone: () => _headingSubscription = null,
      );
    } catch (error, stackTrace) {
      debugPrint('Unable to start compass sensor: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  Future<void> _stopCompassSensor() async {
    final subscription = _headingSubscription;
    _headingSubscription = null;
    await subscription?.cancel();
  }

  void _selectCompassHeading() {
    final speedKnots = speed * 0.539957;
    if (speedKnots < 0.5) {
      _useGpsCogForCompass = false;
    } else if (speedKnots > 1.0) {
      _useGpsCogForCompass = _gpsCogAvailable;
    } else if (_useGpsCogForCompass && !_gpsCogAvailable) {
      _useGpsCogForCompass = false;
    }

    compassHeading = _useGpsCogForCompass
        ? heading
        : (_phoneHeadingAvailable ? _phoneHeading : compassHeading);
  }

  String _compassFieldValue(String field) {
    if (field == 'الاتجاه') {
      return currentPos == null && !_phoneHeadingAvailable
          ? '—'
          : '${compassHeading.toStringAsFixed(0)}°';
    }
    return _fieldValue(field);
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
    _positionSubscription?.cancel();
    _positionSubscription = null;
    _headingSubscription?.cancel();
    _headingSubscription = null;
    mapController.dispose();
    super.dispose();
  }

  void _openMap() {
    setState(() {
      _showCompass = false;
    });
  }

  void _setStart() {
    if (currentPos == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('انتظر حتى يتم تحديد موقع GPS أولاً')),
      );
      return;
    }
    setState(() {
      startPos = currentPos;
      distanceToStart = 0;
      points.add(
        Marker(
          point: startPos!,
          width: 60,
          height: 60,
          child: const Icon(Icons.flag, color: Colors.red, size: 40),
        ),
      );
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم تسجيل نقطة البداية')),
    );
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
        return _etaToDestination();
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

  Future<void> _chooseField(int index) async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 18, 20, 10),
              child: Text(
                'اختر المعلومة',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
            ..._options.map(
              (option) => ListTile(
                title: Text(option, textAlign: TextAlign.right),
                trailing: _fields[index] == option
                    ? const Icon(Icons.check, color: Colors.teal)
                    : null,
                onTap: () => Navigator.pop(context, option),
              ),
            ),
          ],
        ),
      ),
    );
    if (selected != null && mounted) {
      setState(() => _fields[index] = selected);
    }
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

  Future<void> _chooseDestination() async {
    final selected = await showModalBottomSheet<LatLng>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(
              title: Text('اختر وجهة الوصول'),
              subtitle:
                  Text('اختر نقطة محفوظة أو انقر على الخريطة لتحديد نقطة جديدة'),
            ),
            if (startPos != null)
              ListTile(
                leading: const Icon(Icons.flag),
                title: const Text('نقطة البداية'),
                onTap: () => Navigator.pop(sheetContext, startPos),
              ),
            ...List.generate(points.length, (index) {
              final point = points[index].point;
              return ListTile(
                leading: const Icon(Icons.location_on_outlined),
                title: Text('نقطة محفوظة ${index + 1}'),
                subtitle: Text(
                  '${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}',
                ),
                onTap: () => Navigator.pop(sheetContext, point),
              );
            }),
            if (points.isEmpty && startPos == null)
              const ListTile(title: Text('لا توجد نقاط محفوظة بعد')),
          ],
        ),
      ),
    );
    if (selected != null && mounted) _setDestination(selected);
  }

  void _showMenu() {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'GPS BAHAR - MENU',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 14),
              Text('حالة GPS: $_gpsStatus'),
              Text('عدد النقاط المحفوظة: ${points.length}'),
              Text(
                destinationPos == null
                    ? 'وجهة الوصول: غير محددة'
                    : 'وجهة الوصول: ${destinationPos!.latitude.toStringAsFixed(5)}, ${destinationPos!.longitude.toStringAsFixed(5)}',
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  _chooseDestination();
                },
                icon: const Icon(Icons.flag_outlined),
                label: const Text('اختيار وجهة الوصول'),
              ),
              FilledButton.icon(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  _setStart();
                },
                icon: const Icon(Icons.flag),
                label: const Text('تسجيل نقطة البداية'),
              ),
              FilledButton.icon(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  if (startPos == null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('لم يتم تسجيل نقطة البداية بعد'),
                      ),
                    );
                    return;
                  }
                  setState(() => _showCompass = false);
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) mapController.move(startPos!, 14);
                  });
                },
                icon: const Icon(Icons.home),
                label: const Text('العودة إلى نقطة البداية'),
              ),
              FilledButton.icon(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  _openMap();
                },
                icon: const Icon(Icons.map_outlined),
                label: const Text('فتح الخريطة'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showGpsDetails() {
    setState(() {
      _showGpsCard = true;
    });
  }

  Widget _buildCompassBody() {
    return CompassPage(
      heading: compassHeading,
      currentLatitude: currentPos?.latitude,
      currentLongitude: currentPos?.longitude,
      gpsStatus: _gpsStatus,
      fields: _fields,
      valueForField: _compassFieldValue,
      onFieldChanged: (index, value) =>
          setState(() => _fields[index] = value),
      onGpsStatusTap: _onGpsStatusTap,
      onPage: _openMap,
      onMenu: _showMenu,
      onEnter: _showGpsDetails,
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
      valueForField: _fieldValue,
      onMapTap: _setDestination,
      onPage: () => setState(() => _showCompass = true),
      onMenu: _showMenu,
      onEnter: _showGpsDetails,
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
      body: Stack(
        children: [
          _showCompass ? _buildCompassBody() : _buildMapBody(),
          if (_showGpsCard)
            Positioned.fill(
              child: GestureDetector(
                onTap: () => setState(() => _showGpsCard = false),
                child: Container(
                  color: Colors.black54,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.all(24),
                  child: GestureDetector(
                    onTap: () {},
                    child: Card(
                      color: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'معلومات GPS',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              currentPos == null
                                  ? 'لم يتم تحديد الموقع بعد.'
                                  : 'خط العرض: ${currentPos!.latitude.toStringAsFixed(6)}\n'
                                      'خط الطول: ${currentPos!.longitude.toStringAsFixed(6)}\n'
                                      'السرعة: ${(speed * 0.539957).toStringAsFixed(1)} kn\n'
                                      'اتجاه الحركة GPS COG: ${heading.toStringAsFixed(0)}°',
                            ),
                            const SizedBox(height: 16),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton(
                                onPressed: () =>
                                    setState(() => _showGpsCard = false),
                                child: const Text('إغلاق'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      floatingActionButton: null,
    );
  }
}


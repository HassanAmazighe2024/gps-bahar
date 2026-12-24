import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart' hide Path;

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
  LatLng? startPos;
  LatLng? destinationPos;
  List<Marker> points = [];
  double speed = 0;
  double heading = 0;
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

  Widget _buildDataBox(int index, double boxHeight) {
    return Expanded(
      child: GestureDetector(
        onLongPress: () => _chooseField(index),
        child: Container(
          height: boxHeight,
          margin: const EdgeInsets.all(3),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                _fields[index],
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, color: Colors.black54),
              ),
              const SizedBox(height: 5),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _fieldValue(_fields[index]),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCompassBody() {
    return Container(
      color: const Color(0xFF223E44),
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final height = constraints.maxHeight;
            final compact = height < 620;
            final titleSize = (height * 0.035).clamp(18.0, 24.0).toDouble();
            final boxHeight = (height * 0.105).clamp(58.0, 82.0).toDouble();
            final buttonHeight = (height * 0.075).clamp(44.0, 56.0).toDouble();
            final bottomPadding = (height * 0.018).clamp(6.0, 14.0).toDouble();

            return Column(
              children: [
                Padding(
                  padding: EdgeInsets.symmetric(vertical: compact ? 7 : 14),
                  child: Text(
                    'GPS BAHAR',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: titleSize,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                  child: Row(
                    children: List.generate(
                      4,
                      (index) => _buildDataBox(index, boxHeight),
                    ),
                  ),
                ),
                InkWell(
                  borderRadius: BorderRadius.circular(30),
                  onTap: _onGpsStatusTap,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 42),
                    width: 230,
                    margin: EdgeInsets.symmetric(vertical: compact ? 5 : 8),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: Colors.grey.shade300),
                      borderRadius: const BorderRadius.all(
                        Radius.elliptical(120, 30),
                      ),
                    ),
                    child: Text(
                      currentPos == null
                          ? 'GPS: $_gpsStatus'
                          : 'GPS: ${currentPos!.latitude.toStringAsFixed(4)}, ${currentPos!.longitude.toStringAsFixed(4)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Container(
                    width: double.infinity,
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Center(
                      child: LayoutBuilder(
                        builder: (context, compassConstraints) {
                          final side = math
                              .min(
                                compassConstraints.maxWidth,
                                compassConstraints.maxHeight,
                              )
                              .toDouble();
                          return SizedBox(
                            width: side,
                            height: side,
                            child: RepaintBoundary(
                              child: CustomPaint(
                                painter: CompassPainter(heading: heading),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
                Container(
                  margin: const EdgeInsets.fromLTRB(8, 6, 8, 0),
                  padding: EdgeInsets.fromLTRB(8, 6, 8, bottomPadding),
                  decoration: BoxDecoration(
                    color: const Color(0xFF223E44),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      _controlButton('PAGE', Icons.layers_outlined, _openMap,
                          buttonHeight: buttonHeight),
                      _controlButton('MENU', Icons.menu, _showMenu,
                          buttonHeight: buttonHeight),
                      _controlButton('ENTER', Icons.check, _showGpsDetails,
                          buttonHeight: buttonHeight),
                      _controlButton('MARK', Icons.flag_outlined, _addPoint,
                          buttonHeight: buttonHeight),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _controlButton(String label, IconData icon, VoidCallback onPressed,
      {double buttonHeight = 56}) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: SizedBox(
          height: buttonHeight,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDDE3E8),
              foregroundColor: Colors.black87,
              elevation: 0,
              padding: EdgeInsets.zero,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: onPressed,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 22),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMapBody() {
    return Stack(
      children: [
        FlutterMap(
          mapController: mapController,
          options: MapOptions(
            initialCenter: currentPos ?? const LatLng(23.7136, -15.9355),
            initialZoom: 13,
            onTap: (tapPosition, point) => _setDestination(point),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://openstreetmap.org{z}/{x}/{y}.png',
              userAgentPackageName: 'com.bahar.gps.gps_bahar',
            ),
            MarkerLayer(
              markers: [
                if (currentPos != null)
                  Marker(
                    point: currentPos!,
                    width: 60,
                    height: 60,
                    child: const Icon(
                      Icons.navigation,
                      color: Colors.green,
                      size: 40,
                    ),
                  ),
                ...points.map((marker) => Marker(
                      point: marker.point,
                      width: marker.width,
                      height: marker.height,
                      child: GestureDetector(
                        onTap: () => _setDestination(marker.point),
                        child: marker.child,
                      ),
                    )),
                if (destinationPos != null)
                  Marker(
                    point: destinationPos!,
                    width: 52,
                    height: 52,
                    child: const Icon(Icons.flag, color: Colors.red, size: 42),
                  ),
              ],
            ),
            if (destinationPos != null && currentPos != null)
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: [currentPos!, destinationPos!],
                    color: Colors.red,
                    strokeWidth: 3,
                  ),
                ],
              ),
          ],
        ),
        Positioned(
          top: 10,
          left: 10,
          right: 10,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Column(
                    children: [
                      const Text('السرعة'),
                      Text(
                        '${speed.toStringAsFixed(1)} km/h',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  Column(
                    children: [
                      const Text('DIST / ETA'),
                      Text(
                        destinationPos == null
                            ? '—'
                            : '${(distanceToDestination / 1852).toStringAsFixed(2)} nm / ${_etaToDestination()}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  Column(
                    children: [
                      const Text('الاتجاه'),
                      Text(
                        '${heading.toStringAsFixed(0)}°',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF223E44),
      appBar: _showCompass
          ? null
          : AppBar(
              title: const Text('GPS Bahar - جي بي إس البحر'),
              backgroundColor: Colors.teal,
              foregroundColor: Colors.white,
              actions: [
                IconButton(
                  tooltip: 'Compass',
                  onPressed: () => setState(() => _showCompass = true),
                  icon: const Icon(Icons.explore_outlined),
                ),
              ],
            ),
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
      floatingActionButton: _showCompass
          ? null
          : Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                FloatingActionButton.extended(
                  heroTag: 'fab_start',
                  onPressed: _setStart,
                  label: const Text('نقطة البداية'),
                  icon: const Icon(Icons.flag),
                ),
                const SizedBox(height: 10),
                FloatingActionButton.extended(
                  heroTag: 'fab_dest',
                  onPressed: _chooseDestination,
                  label: const Text('اختيار الوجهة'),
                  icon: const Icon(Icons.flag_outlined),
                ),
                const SizedBox(height: 10),
                FloatingActionButton.extended(
                  heroTag: 'fab_add_point',
                  onPressed: _addPoint,
                  label: const Text('سجل نقطة صيد'),
                  icon: const Icon(Icons.add_location),
                ),
                const SizedBox(height: 10),
                FloatingActionButton.extended(
                  heroTag: 'fab_back_start',
                  onPressed: () {
                    if (startPos != null) {
                      mapController.move(startPos!, 14);
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('لم يتم تسجيل نقطة البداية بعد'),
                        ),
                      );
                    }
                  },
                  label: const Text('العودة للبداية'),
                  icon: const Icon(Icons.home),
                ),
              ],
            ),
    );
  }
}

class CompassPainter extends CustomPainter {
  const CompassPainter({required this.heading});

  final double heading;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 50 || size.height < 50) return;

    final safeHeading =
        heading.isFinite && heading >= 0 ? heading % 360 : 0.0;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.max(
      10.0,
      math.min(size.width, size.height) / 2 - 12,
    );

    canvas.drawCircle(
      center,
      radius,
      Paint()..color = const Color(0xFFE8EDE6),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = Colors.grey.shade500
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-safeHeading * math.pi / 180);

    final tickPaint = Paint()
      ..color = Colors.black87
      ..strokeWidth = 1.5;
    for (int i = 0; i < 360; i += 10) {
      final angle = i * math.pi / 180;
      final outer = radius - 5;
      final inner = radius - (i % 30 == 0 ? 18 : 11);
      canvas.drawLine(
        Offset(math.sin(angle) * inner, -math.cos(angle) * inner),
        Offset(math.sin(angle) * outer, -math.cos(angle) * outer),
        tickPaint,
      );
    }

    _drawLabel(canvas, 'N', const Offset(0, -1), radius - 35,
        color: Colors.red, fontSize: 22);
    _drawLabel(canvas, 'E', const Offset(1, 0), radius - 35,
        color: Colors.black87, fontSize: 18);
    _drawLabel(canvas, 'S', const Offset(0, 1), radius - 35,
        color: Colors.black87, fontSize: 18);
    _drawLabel(canvas, 'W', const Offset(-1, 0), radius - 35,
        color: Colors.black87, fontSize: 18);

    for (final degree in [45, 135, 225, 315]) {
      final angle = degree * math.pi / 180;
      final position = Offset(
        math.sin(angle) * (radius - 54),
        -math.cos(angle) * (radius - 54),
      );
      _drawText(canvas, '$degree', position, 11, Colors.black87);
    }

    canvas.restore();

    canvas.save();
    canvas.translate(center.dx, center.dy);
    final triangle = Path()
      ..moveTo(0, -radius + 38)
      ..lineTo(30, 20)
      ..quadraticBezierTo(30, 28, 22, 28)
      ..lineTo(-22, 28)
      ..quadraticBezierTo(-30, 28, -30, 20)
      ..close();
    canvas.drawPath(
      triangle,
      Paint()
        ..color = Colors.black
        ..style = PaintingStyle.fill,
    );
    canvas.restore();
  }

  void _drawLabel(
    Canvas canvas,
    String label,
    Offset direction,
    double distance, {
    required Color color,
    required double fontSize,
  }) {
    _drawText(canvas, label, direction * distance, fontSize, color);
  }

  void _drawText(
    Canvas canvas,
    String text,
    Offset position,
    double fontSize,
    Color color,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      position - Offset(painter.width / 2, painter.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant CompassPainter oldDelegate) {
    return oldDelegate.heading != heading;
  }
}

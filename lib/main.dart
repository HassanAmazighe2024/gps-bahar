import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'models/app_settings.dart';
import 'models/waypoint.dart';
import 'pages/compass_page.dart';
import 'pages/general_page.dart';
import 'pages/locations_page.dart';
import 'pages/map_page.dart';
import 'services/app_settings_service.dart';
import 'services/compass_service.dart';
import 'services/gps_service.dart';
import 'services/points_service.dart';
import 'utils/app_text.dart';
import 'utils/coordinate_formatter.dart';
import 'utils/distance_formatter.dart';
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

class GpsBaharApp extends StatefulWidget {
  const GpsBaharApp({super.key});

  @override
  State<GpsBaharApp> createState() => _GpsBaharAppState();
}

class _GpsBaharAppState extends State<GpsBaharApp> {
  late final AppSettingsController _settingsController = AppSettingsController();

  @override
  void initState() {
    super.initState();
    _settingsController.addListener(_onSettingsChanged);
    unawaited(_settingsController.load());
  }

  void _onSettingsChanged() => setState(() {});

  @override
  void dispose() {
    _settingsController.removeListener(_onSettingsChanged);
    _settingsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _settingsController,
      builder: (context, _) => MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: Locale(_settingsController.settings.language == AppLanguage.arabic ? 'ar' : 'en'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      title: 'GPS Bahar',
      theme: ThemeData(primarySwatch: Colors.teal, useMaterial3: true),
      home: HomePage(settingsController: _settingsController),
    ),
    );
  }
}

class _WaypointSaveDetails {
  const _WaypointSaveDetails({
    required this.name,
    required this.note,
    required this.createdAt,
    required this.setAsDestination,
  });

  final String name;
  final String note;
  final DateTime createdAt;
  final bool setAsDestination;
}

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.settingsController});

  final AppSettingsController settingsController;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  final MapController mapController = MapController();
  final ValueNotifier<LatLng?> _currentPositionNotifier =
      ValueNotifier<LatLng?>(null);
  AppSettingsController get _settingsController => widget.settingsController;
  final GpsService _gpsService = const GpsService();
  final PointsService _pointsService = const PointsService();
  final CompassService _compassService = CompassService();
  StreamSubscription<Position>? _positionSubscription;
  StreamSubscription<CompassReading>? _compassSubscription;
  Future<void> _compassStopFuture = Future<void>.value();
  bool _compassStarting = false;
  int _compassLifecycleGeneration = 0;
  bool _compassTrueNorthAvailable = false;
  double? _deviceHeading;
  double? _targetBearing;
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
    _settingsController.addListener(_onSettingsChanged);
    unawaited(_settingsController.load());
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
    _startCompassSensor();
  }

  void _onSettingsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _appIsActive = true;
      unawaited(_settingsController.applyBrightness());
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

  Future<void> _stopGps() async {
    _gpsLifecycleGeneration++;
    _gpsStarting = false;
    final subscription = _positionSubscription;
    _positionSubscription = null;
    await subscription?.cancel();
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
    if (mounted) {
      setState(() {
        _deviceHeading = null;
        _compassTrueNorthAvailable = false;
      });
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
        setState(() {
          _deviceHeading = null;
          _compassTrueNorthAvailable = false;
        });
        return;
      }

      _compassSubscription = _compassService.getHeadingStream().listen(
        (reading) {
          if (!_isCompassStartCurrent(generation)) return;
          setState(() {
            _deviceHeading = reading.heading;
            _compassTrueNorthAvailable = reading.isTrueNorth;
          });
        },
        onError: (Object error, StackTrace stackTrace) {
          debugPrint('Compass sensor stream error: $error');
          debugPrintStack(stackTrace: stackTrace);
          if (!_isCompassStartCurrent(generation)) return;
          _compassSubscription = null;
          setState(() {
            _deviceHeading = null;
            _compassTrueNorthAvailable = false;
          });
        },
        onDone: () {
          if (!_isCompassStartCurrent(generation)) return;
          _compassSubscription = null;
          setState(() {
            _deviceHeading = null;
            _compassTrueNorthAvailable = false;
          });
        },
        cancelOnError: true,
      );
    } catch (error, stackTrace) {
      debugPrint('Unable to start compass sensor: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (_isCompassStartCurrent(generation)) {
        setState(() {
          _deviceHeading = null;
          _compassTrueNorthAvailable = false;
        });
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
        setState(() {
          _gpsStatus = 'إذن الموقع مرفوض';
        });
        return;
      }
      if (permission == LocationPermission.deniedForever) {
        setState(() {
          _gpsStatus = 'فعّل إذن الموقع من إعدادات التطبيق';
        });
        return;
      }

      final serviceEnabled = await _gpsService.isLocationServiceEnabled();
      if (!_isGpsStartCurrent(generation)) return;
      if (!serviceEnabled) {
        setState(() {
          _gpsStatus = 'شغّل GPS من إعدادات الهاتف';
        });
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
          _compassService.setLocation(
            latitude: p.latitude,
            longitude: p.longitude,
            altitudeMeters: p.altitude.isFinite ? p.altitude : 0,
          );
          final nextPosition = LatLng(p.latitude, p.longitude);
          _currentPositionNotifier.value = nextPosition;
          final nextTargetBearing = _calculateTargetBearing(
            startLatitude: p.latitude,
            startLongitude: p.longitude,
            destination: destinationPos,
          );
          setState(() {
            currentPos = nextPosition;
            _gpsStatus = 'GPS متصل';
            speed = p.speed.isFinite && p.speed > 0 ? p.speed * 3.6 : 0;
            if (p.heading.isFinite && p.heading >= 0) {
              heading = p.heading % 360;
            }
            _targetBearing = nextTargetBearing;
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
          if (mounted) {
            setState(() => _gpsStatus = 'خطأ في استقبال GPS');
          }
        },
        onDone: () {
          if (!_isGpsStartCurrent(generation)) return;
          _positionSubscription = null;
          if (mounted && _appIsActive) {
            setState(
              () => _gpsStatus = 'انقطع تدفق GPS؛ اضغط لإعادة المحاولة',
            );
          }
        },
      );
    } catch (error, stackTrace) {
      debugPrint('Unable to start GPS position stream: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (_isGpsStartCurrent(generation)) {
        if (mounted) {
          setState(() => _gpsStatus = 'تعذر تشغيل GPS');
        }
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
    _settingsController.removeListener(_onSettingsChanged);
    _settingsController.dispose();
    _positionSubscription?.cancel();
    _positionSubscription = null;
    _compassSubscription?.cancel();
    _compassSubscription = null;
    unawaited(_compassService.dispose());
    mapController.dispose();
    _currentPositionNotifier.dispose();
    super.dispose();
  }

  void _openMap() {
    if (!mounted) return;
    setState(() => _showCompass = false);
    unawaited(_stopCompassSensor());
  }

  void _openCompass() {
    if (!mounted) return;
    setState(() => _showCompass = true);
    unawaited(_startCompassSensor());
  }

  double? _calculateTargetBearing({
    required double startLatitude,
    required double startLongitude,
    required LatLng? destination,
  }) {
    if (destination == null) return null;
    return _gpsService.bearingBetween(
      startLatitude: startLatitude,
      startLongitude: startLongitude,
      endLatitude: destination.latitude,
      endLongitude: destination.longitude,
    );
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

      final nextDestination = selected == null
          ? null
          : LatLng(selected.latitude, selected.longitude);
      final nextTargetBearing = currentPos == null
          ? null
          : _calculateTargetBearing(
              startLatitude: currentPos!.latitude,
              startLongitude: currentPos!.longitude,
              destination: nextDestination,
            );
      setState(() {
        waypoints = List<Waypoint>.of(saved.waypoints);
        _selectedWaypointId = selected?.id;
        destinationPos = nextDestination;
        _targetBearing = nextTargetBearing;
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
          SnackBar(content: Text(AppText.of(context, 'تعذّر تحميل المواقع المحفوظة'))),
        );
      }
    }
  }

  Future<_WaypointSaveDetails?> _askWaypointName(
    LatLng position,
  ) async {
    var nextNameIndex = waypoints.length + 1;
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    String defaultWaypointName(int index) => isArabic ? 'نقطة $index' : 'Waypoint $index';
    while (waypoints.any(
      (waypoint) => waypoint.name == defaultWaypointName(nextNameIndex),
    )) {
      nextNameIndex++;
    }

    final nameController = TextEditingController(
      text: defaultWaypointName(nextNameIndex),
    );
    final noteController = TextEditingController();
    final capturedAt = DateTime.now();

    String twoDigits(int value) => value.toString().padLeft(2, '0');
    final dateText =
        '${twoDigits(capturedAt.day)} / ${twoDigits(capturedAt.month)} / ${capturedAt.year}';
    final timeText =
        '${twoDigits(capturedAt.hour)}:${twoDigits(capturedAt.minute)}:${twoDigits(capturedAt.second)}';

    final result = await showDialog<_WaypointSaveDetails>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (dialogContext) {
        String? validationError;

        return StatefulBuilder(
          builder: (dialogContext, setDialogState) => Directionality(
            textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
            child: Dialog(
              backgroundColor: Colors.white,
              insetPadding: const EdgeInsets.symmetric(horizontal: 22),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              child: Stack(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight:
                            MediaQuery.sizeOf(dialogContext).height * 0.82,
                      ),
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 62,
                              height: 62,
                              decoration: const BoxDecoration(
                                color: Color(0xFFDDE3E8),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.flag,
                                size: 32,
                                color: Color(0xFF2F3A44),
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: nameController,
                              autofocus: true,
                              maxLength: 35,
                              textAlign: TextAlign.center,
                              textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
                              decoration: InputDecoration(
                                hintText: AppText.of(context, 'اسم الموقع'),
                                errorText: validationError,
                                counterText: '',
                                filled: true,
                                fillColor: const Color(0xFFF2F2F2),
                                border: const OutlineInputBorder(
                                  borderRadius:
                                      BorderRadius.all(Radius.circular(14)),
                                  borderSide: BorderSide.none,
                                ),
                                enabledBorder: const OutlineInputBorder(
                                  borderRadius:
                                      BorderRadius.all(Radius.circular(14)),
                                  borderSide: BorderSide.none,
                                ),
                                focusedBorder: const OutlineInputBorder(
                                  borderRadius:
                                      BorderRadius.all(Radius.circular(14)),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.5,
                                height: 0.9,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Container(
                              width: double.infinity,
                              padding:
                                  const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF2F2F2),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Directionality(
                                textDirection: TextDirection.ltr,
                                child: Column(
                                  children: [
                                    Text(
                                      formatCoordinate(
                                        position.latitude,
                                        latitude: true,
                                        format: _settingsController.settings.coordinateFormat,
                                      ),
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: -0.5,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      formatCoordinate(
                                        position.longitude,
                                        latitude: false,
                                        format: _settingsController.settings.coordinateFormat,
                                      ),
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: -0.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Container(
                              width: double.infinity,
                              padding:
                                  const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF2F2F2),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    dateText,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -0.5,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    timeText,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -0.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: noteController,
                              textAlign: TextAlign.center,
                              textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
                              maxLines: 2,
                              maxLength: 120,
                              decoration: InputDecoration(
                                hintText: AppText.of(context, 'ملاحظة...'),
                                counterText: '',
                                filled: true,
                                fillColor: Color(0xFFF2F2F2),
                                border: OutlineInputBorder(
                                  borderRadius:
                                      BorderRadius.all(Radius.circular(14)),
                                  borderSide: BorderSide.none,
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius:
                                      BorderRadius.all(Radius.circular(14)),
                                  borderSide: BorderSide.none,
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius:
                                      BorderRadius.all(Radius.circular(14)),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Directionality(
                              textDirection: TextDirection.ltr,
                              child: Row(
                              key: const ValueKey('waypointDialogActionButtonsRow'),
                              children: [
                                Expanded(
                                  child: SizedBox(
                                    height: 52,
                                    child: ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor:
                                            const Color(0xFF7A8A99),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(14),
                                        ),
                                      ),
                                      onPressed: () {
                                        final name =
                                            nameController.text.trim();
                                        if (name.isEmpty) {
                                          setDialogState(() {
                                            validationError =
                                                AppText.of(context, 'اكتب اسماً للموقع');
                                          });
                                          return;
                                        }
                                        Navigator.of(dialogContext).pop(
                                          _WaypointSaveDetails(
                                            name: name,
                                            note: noteController.text.trim(),
                                            createdAt: capturedAt,
                                            setAsDestination: true,
                                          ),
                                        );
                                      },
                                      child: Text(
                                        AppText.of(context, 'الذهاب إلى'),
                                        textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 17,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: SizedBox(
                                    height: 52,
                                    child: ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor:
                                            const Color(0xFF2F3A44),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(14),
                                        ),
                                      ),
                                      onPressed: () {
                                        final name =
                                            nameController.text.trim();
                                        if (name.isEmpty) {
                                          setDialogState(() {
                                            validationError =
                                                AppText.of(context, 'اكتب اسماً للموقع');
                                          });
                                          return;
                                        }
                                        Navigator.of(dialogContext).pop(
                                          _WaypointSaveDetails(
                                            name: name,
                                            note: noteController.text.trim(),
                                            createdAt: capturedAt,
                                            setAsDestination: false,
                                          ),
                                        );
                                      },
                                      child: const Text(
                                        'ENTER',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 17,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 1,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 8,
                    left: 8,
                    child: GestureDetector(
                      onTap: () => Navigator.pop(dialogContext),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: const Color(0xFF8E1F1F),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.close,
                          size: 22,
                          weight: 900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    nameController.dispose();
    noteController.dispose();
    return result;
  }

  Future<void> _saveWaypoint(LatLng position) async {
    await _waypointsReady;
    if (!mounted) return;
    final details = await _askWaypointName(position);
    if (details == null || !mounted) return;

    final waypoint = Waypoint(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: details.name,
      latitude: position.latitude,
      longitude: position.longitude,
      note: details.note,
      createdAt: details.createdAt,
    );
    final updatedWaypoints = List<Waypoint>.of(waypoints)..add(waypoint);
    final updatedDestinationId =
        details.setAsDestination ? waypoint.id : _selectedWaypointId;

    try {
      await _pointsService.save(
        waypoints: updatedWaypoints,
        selectedDestinationId: updatedDestinationId,
      );
      if (!mounted) return;

      setState(() {
        waypoints = updatedWaypoints;
        if (details.setAsDestination) {
          _selectedWaypointId = waypoint.id;
          destinationPos = position;
          _targetBearing = currentPos == null
              ? null
              : _calculateTargetBearing(
                  startLatitude: currentPos!.latitude,
                  startLongitude: currentPos!.longitude,
                  destination: position,
                );
          distanceToDestination = currentPos == null
              ? 0
              : _gpsService.distanceBetween(
                  startLatitude: currentPos!.latitude,
                  startLongitude: currentPos!.longitude,
                  endLatitude: position.latitude,
                  endLongitude: position.longitude,
                );
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            details.setAsDestination
                ? (Localizations.localeOf(context).languageCode == 'ar' ? 'تم حفظ الموقع وتعيينه كوجهة: ${details.name}' : 'Waypoint saved and set as destination: ${details.name}')
                : (Localizations.localeOf(context).languageCode == 'ar' ? 'تم حفظ الموقع: ${details.name}' : 'Waypoint saved: ${details.name}'),
          ),
        ),
      );
    } catch (error, stackTrace) {
      debugPrint('Unable to save waypoint: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppText.of(context, 'تعذّر حفظ الموقع في الهاتف'))),
      );
    }
  }

  Future<void> _addPoint() async {
    final position = currentPos;
    if (position == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppText.of(context, 'انتظر حتى يتم تحديد موقع GPS'))),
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
      _targetBearing = currentPos == null
          ? null
          : _calculateTargetBearing(
              startLatitude: currentPos!.latitude,
              startLongitude: currentPos!.longitude,
              destination: position,
            );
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
        _targetBearing = null;
        distanceToDestination = 0;
      }
    });
  }

  String get _selectedDestinationName {
    final selectedId = _selectedWaypointId;
    if (selectedId == null) return '—';

    for (final waypoint in waypoints) {
      if (waypoint.id == selectedId) return waypoint.name;
    }
    return '—';
  }

  String _fieldValue(String field) {
    switch (field) {
      case 'السرعة':
        return '${(speed * 0.539957).toStringAsFixed(1)} kn';
      case 'المسافة':
        return destinationPos == null || currentPos == null
            ? '—'
            : formatDistance(
                distanceToDestination,
                unit: _settingsController.settings.distanceUnit,
              );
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
        return '${formatCoordinate(
          currentPos!.latitude,
          latitude: true,
          format: _settingsController.settings.coordinateFormat,
        )}\n'
            '${formatCoordinate(
              currentPos!.longitude,
              latitude: false,
              format: _settingsController.settings.coordinateFormat,
            )}';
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
    unawaited(_stopCompassSensor());
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => GeneralPage(
              settingsController: _settingsController,
              onOpenWaypoints: _openLocationsPage,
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

  Future<void> _openLocationsPage() async {
    await _waypointsReady;
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LocationsPage(
          waypoints: List<Waypoint>.unmodifiable(waypoints),
          selectedWaypointId: _selectedWaypointId,
          currentPosition: _currentPositionNotifier,
          distanceUnit: _settingsController.settings.distanceUnit,
          onSelect: _selectDestination,
          onDelete: _deleteWaypoint,
        ),
      ),
    );
  }

  Widget _buildCompassBody() {
    return CompassPage(
      heading: 0,
      deviceHeading: _deviceHeading,
      targetBearing: _compassTrueNorthAvailable ? _targetBearing : null,
      currentLatitude: currentPos?.latitude,
      currentLongitude: currentPos?.longitude,
      gpsStatus: _gpsStatus,
      targetName: _selectedDestinationName,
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
      coordinateFormat: _settingsController.settings.coordinateFormat,
      valueForField: _mapFieldValue,
      onMapLongPress: (position) => unawaited(_saveWaypoint(position)),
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

  void _handlePageSwipe(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (velocity.abs() < 250) return;

    final showCompass = velocity > 0;
    if (showCompass != _showCompass) {
      if (showCompass) {
        _openCompass();
      } else {
        _openMap();
      }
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


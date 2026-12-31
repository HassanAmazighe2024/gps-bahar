import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'models/app_settings.dart';
import 'models/track.dart';
import 'models/waypoint.dart';
import 'pages/compass_page.dart';
import 'pages/general_page.dart';
import 'pages/locations_page.dart';
import 'pages/map_page.dart';
import 'pages/tracks_page.dart';
import 'services/account_sync_controller.dart';
import 'services/app_settings_service.dart';
import 'services/gps_service.dart';
import 'services/satellite_service.dart';
import 'services/points_service.dart';
import 'services/track_service.dart';
import 'utils/app_text.dart';
import 'utils/coordinate_formatter.dart';
import 'utils/distance_formatter.dart';
import 'utils/navigation_utils.dart';
import 'widgets/map_markers/mark_icon.dart';
import 'widgets/account_sheet.dart';
import 'widgets/map_markers/mark_picker.dart';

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
  late final AccountSyncController _accountController = AccountSyncController();
  late final AppSettingsController _settingsController = AppSettingsController(
    onLocalChanged: () => _accountController.markLocalDataChanged('settings'),
  );

  @override
  void initState() {
    super.initState();
    _settingsController.addListener(_onSettingsChanged);
    unawaited(_settingsController.load());
    unawaited(_accountController.initialize());
  }

  void _onSettingsChanged() => setState(() {});

  @override
  void dispose() {
    _settingsController.removeListener(_onSettingsChanged);
    _settingsController.dispose();
    _accountController.dispose();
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
      home: HomePage(
        settingsController: _settingsController,
        accountController: _accountController,
      ),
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
  const HomePage({
    super.key,
    required this.settingsController,
    required this.accountController,
  });

  final AppSettingsController settingsController;
  final AccountSyncController accountController;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  final MapController mapController = MapController();
  final ValueNotifier<LatLng?> _currentPositionNotifier =
      ValueNotifier<LatLng?>(null);
  AppSettingsController get _settingsController => widget.settingsController;
  final GpsService _gpsService = const GpsService();
  late final PointsService _pointsService = PointsService(
    onLocalChanged: () => widget.accountController.markLocalDataChanged('waypoints'),
  );
  late final TrackService _trackService = TrackService(
    onLocalChanged: () => widget.accountController.markLocalDataChanged('tracks'),
  );
  final GpsSatelliteService _satelliteService = GpsSatelliteService();
  StreamSubscription<Position>? _positionSubscription;
  double? _targetBearing;
  bool _gpsStarting = false;
  bool _appIsActive = true;
  int _gpsLifecycleGeneration = 0;
  int _lastAccountRestoreRevision = 0;
  String _gpsStatus = 'جارٍ طلب إذن الموقع';
  LatLng? currentPos;
  DateTime? currentPosTimestamp;
  LatLng? destinationPos;
  Track? _displayedTrack;
  late Future<void> _tracksReady;
  List<Waypoint> waypoints = [];
  String? _selectedWaypointId;
  late Future<void> _waypointsReady;
  double speed = 0;
  double? gpsAccuracyMeters;
  double heading = 0;
  double distanceToDestination = 0;
  bool _showCompass = true;
  Timer? _arrivalTimeRefreshTimer;
  Timer? _gpsRetryTimer;

  List<String> get _fields => _settingsController.settings.compassFields;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _settingsController.addListener(_onSettingsChanged);
    widget.accountController.addListener(_onAccountSyncChanged);
    _lastAccountRestoreRevision = widget.accountController.restoreRevision;
    _trackService.addListener(_onTrackServiceChanged);
    _satelliteService.satelliteCount.addListener(_onSatelliteCountChanged);
    _tracksReady = _loadTracks();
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

  void _onSatelliteCountChanged() {
    if (mounted) setState(() {});
  }

  void _onSettingsChanged() {
    if (mounted) setState(() {});
  }

  void _onAccountSyncChanged() {
    if (!mounted) return;
    final revision = widget.accountController.restoreRevision;
    if (revision != _lastAccountRestoreRevision) {
      _lastAccountRestoreRevision = revision;
      unawaited(_reloadDataAfterCloudSync());
    }
  }

  Future<void> _reloadDataAfterCloudSync() async {
    await _settingsController.reload();
    await _loadWaypoints();
    try {
      await _tracksReady;
    } catch (_) {
      // Reload still attempts to read the cloud-merged local file.
    }
    await _trackService.reload();
    if (mounted) setState(() {});
  }

  void _openAccountSheet() {
    if (!mounted) return;
    unawaited(showAccountSheet(context, widget.accountController));
  }

  Future<void> _loadTracks() async {
    try {
      await _trackService.load();
    } catch (error, stackTrace) {
      debugPrint('Unable to load saved tracks: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppText.of(context, 'تعذّر تحميل المسارات'))),
      );
    }
  }

  void _onTrackServiceChanged() {
    if (!mounted) return;
    final displayed = _displayedTrack;
    if (displayed != null &&
        _trackService.activeTrack?.id != displayed.id &&
        !_trackService.tracks.any((track) => track.id == displayed.id)) {
      _displayedTrack = null;
    }
    setState(() {});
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
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _appIsActive = true;
      unawaited(_settingsController.applyBrightness());
      unawaited(widget.accountController.syncIfEnabled());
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
    _gpsRetryTimer?.cancel();
    _gpsRetryTimer = null;
    _gpsStarting = false;
    final subscription = _positionSubscription;
    _positionSubscription = null;
    unawaited(_satelliteService.stop());
    if (mounted) setState(() => gpsAccuracyMeters = null);
    await subscription?.cancel();
    await _trackService.flush();
  }

  bool _isGpsStartCurrent(int generation) {
    return mounted && _appIsActive && generation == _gpsLifecycleGeneration;
  }

  void _scheduleGpsRetry() {
    _gpsRetryTimer?.cancel();
    if (!mounted || !_appIsActive) return;
    _gpsRetryTimer = Timer(const Duration(seconds: 3), () {
      _gpsRetryTimer = null;
      if (mounted &&
          _appIsActive &&
          !_gpsStarting &&
          _positionSubscription == null) {
        unawaited(_startGps());
      }
    });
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
        unawaited(_satelliteService.stop());
        setState(() {
          gpsAccuracyMeters = null;
          _gpsStatus = 'إذن الموقع مرفوض';
        });
        return;
      }
      if (permission == LocationPermission.deniedForever) {
        unawaited(_satelliteService.stop());
        setState(() {
          gpsAccuracyMeters = null;
          _gpsStatus = 'فعّل إذن الموقع من إعدادات التطبيق';
        });
        return;
      }

      final serviceEnabled = await _gpsService.isLocationServiceEnabled();
      if (!_isGpsStartCurrent(generation)) return;
      if (!serviceEnabled) {
        unawaited(_satelliteService.stop());
        setState(() {
          gpsAccuracyMeters = null;
          _gpsStatus = 'شغّل GPS من إعدادات الهاتف';
        });
        return;
      }

      unawaited(_satelliteService.start());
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
          final nextPosition = LatLng(p.latitude, p.longitude);
          _currentPositionNotifier.value = nextPosition;
          final nextTargetBearing = _calculateTargetBearing(
            startLatitude: p.latitude,
            startLongitude: p.longitude,
            destination: destinationPos,
          );
          setState(() {
            currentPos = nextPosition;
            currentPosTimestamp = p.timestamp;
            gpsAccuracyMeters =
                p.accuracy.isFinite && p.accuracy >= 0 ? p.accuracy : null;
            _gpsStatus = 'GPS متصل';
            speed = p.speed.isFinite && p.speed > 0 ? p.speed * 3.6 : 0;
            // COG is valid only while moving; keep the last valid GPS course
            // during stops or brief GPS heading dropouts. Never use phone sensors.
            if (p.speed.isFinite &&
                p.speed >= 0.5 &&
                p.heading.isFinite &&
                p.heading >= 0 &&
                p.heading < 360) {
              heading = p.heading;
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
          unawaited(_recordTrackPosition(p));
        },
        cancelOnError: true,
        onError: (Object error, StackTrace stackTrace) {
          debugPrint('GPS position stream error: $error');
          if (!_isGpsStartCurrent(generation)) return;
          _positionSubscription = null;
          unawaited(_satelliteService.stop());
          if (mounted) {
            setState(() {
              gpsAccuracyMeters = null;
              _gpsStatus = 'خطأ في استقبال GPS؛ جارٍ إعادة الاتصال';
            });
          }
          _scheduleGpsRetry();
        },
        onDone: () {
          if (!_isGpsStartCurrent(generation)) return;
          _positionSubscription = null;
          unawaited(_satelliteService.stop());
          if (mounted && _appIsActive) {
            setState(() {
              gpsAccuracyMeters = null;
              _gpsStatus = 'انقطع تدفق GPS؛ جارٍ إعادة الاتصال';
            });
          }
          _scheduleGpsRetry();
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
    _gpsRetryTimer?.cancel();
    _settingsController.removeListener(_onSettingsChanged);
    widget.accountController.removeListener(_onAccountSyncChanged);
    _trackService.removeListener(_onTrackServiceChanged);
    _satelliteService.satelliteCount.removeListener(_onSatelliteCountChanged);
    _satelliteService.dispose();
    unawaited(_trackService.flush());
    _trackService.dispose();
    _positionSubscription?.cancel();
    _positionSubscription = null;
    mapController.dispose();
    _currentPositionNotifier.dispose();
    super.dispose();
  }

  void _openMap() {
    if (!mounted) return;
    setState(() => _showCompass = false);
  }

  void _openCompass() {
    if (!mounted) return;
    setState(() => _showCompass = true);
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


  String _twoDigits(int value) => value.toString().padLeft(2, '0');

  String _formatDate(DateTime value) {
    final local = value.toLocal();
    return '${_twoDigits(local.day)}/${_twoDigits(local.month)}/${local.year}';
  }

  String _formatTime(DateTime value) {
    final local = value.toLocal();
    return '${_twoDigits(local.hour)}:${_twoDigits(local.minute)}';
  }

  String _formatTrackStamp(DateTime value) =>
      '${_formatDate(value)}   ${_formatTime(value)}';

  String _formatTrackDuration(Duration duration) {
    final hours = duration.inHours.toString().padLeft(2, '0');
    final minutes =
        duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    return '$hours:$minutes';
  }

  Future<String?> _askTrackName() async {
    final controller = TextEditingController();
    String? validationError;
    final isArabic =
        Localizations.localeOf(context).languageCode == 'ar';

    final result = await showDialog<String>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (dialogContext) => StatefulBuilder(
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
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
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
                          Icons.route_outlined,
                          size: 32,
                          color: Color(0xFF2F3A44),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        AppText.of(context, 'حفظ المسار'),
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF2F3A44),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: controller,
                        autofocus: true,
                        maxLength: 35,
                        textAlign: TextAlign.center,
                        textDirection:
                            isArabic ? TextDirection.rtl : TextDirection.ltr,
                        decoration: InputDecoration(
                          hintText: AppText.of(context, 'اسم المسار'),
                          errorText: validationError,
                          counterText: '',
                          filled: true,
                          fillColor: const Color(0xFFF2F2F2),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Row(
                          children: [
                            Expanded(
                              child: SizedBox(
                                height: 52,
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF7A8A99),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  onPressed: () {
                                    final name = controller.text.trim();
                                    if (name.isEmpty) {
                                      setDialogState(() {
                                        validationError = AppText.of(
                                          context,
                                          'اكتب اسماً للمسار',
                                        );
                                      });
                                      return;
                                    }
                                    Navigator.of(dialogContext).pop(name);
                                  },
                                  child: Text(
                                    AppText.of(context, 'حفظ'),
                                    style: const TextStyle(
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
                                    backgroundColor: const Color(0xFF2F3A44),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  onPressed: () =>
                                      Navigator.of(dialogContext).pop(),
                                  child: Text(
                                    AppText.of(context, 'إلغاء'),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 17,
                                      fontWeight: FontWeight.w900,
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
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    controller.dispose();
    return result;
  }

  Future<void> _toggleTrackRecording() async {
    if (!_trackService.isRecording) {
      final position = currentPos;
      if (position == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppText.of(context, 'انتظر حتى يتم تحديد موقع GPS'),
            ),
          ),
        );
        return;
      }

      try {
        await _trackService.startRecording(
          latitude: position.latitude,
          longitude: position.longitude,
          recordedAt: currentPosTimestamp ?? DateTime.now(),
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppText.of(context, 'بدأ تسجيل المسار'))),
        );
      } catch (error, stackTrace) {
        debugPrint('Unable to start track recording: $error');
        debugPrintStack(stackTrace: stackTrace);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppText.of(context, 'تعذّر بدء التسجيل'))),
        );
      }
      return;
    }

    final name = await _askTrackName();
    if (name == null || !mounted) return;

    try {
      final saved = await _trackService.stopRecording(name: name);
      if (!mounted) return;
      setState(() => _displayedTrack = saved);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppText.of(context, 'تم حفظ المسار'))),
      );
    } catch (error, stackTrace) {
      debugPrint('Unable to stop and save track: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppText.of(context, 'تعذّر حفظ المسار'))),
      );
    }
  }

  Future<void> _setTrackColor(int colorValue) async {
    try {
      await _trackService.setSelectedColor(colorValue);
    } catch (error, stackTrace) {
      debugPrint('Unable to save track color: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppText.of(context, 'تعذّر حفظ لون المسار'))),
      );
    }
  }

  void _showSavedTrackOnMap(Track track) {
    Navigator.of(context).popUntil((route) => route.isFirst);
    if (!mounted) return;
    setState(() {
      _displayedTrack = track;
      _showCompass = false;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || track.points.isEmpty) return;
      final latitudes = track.points.map((point) => point.latitude);
      final longitudes = track.points.map((point) => point.longitude);
      final minLatitude = latitudes.reduce((a, b) => a < b ? a : b);
      final maxLatitude = latitudes.reduce((a, b) => a > b ? a : b);
      final minLongitude = longitudes.reduce((a, b) => a < b ? a : b);
      final maxLongitude = longitudes.reduce((a, b) => a > b ? a : b);
      final center = LatLng(
        (minLatitude + maxLatitude) / 2,
        (minLongitude + maxLongitude) / 2,
      );
      final span = math.max(
        maxLatitude - minLatitude,
        maxLongitude - minLongitude,
      ).toDouble();
      final zoom = span < 0.01
          ? 14.0
          : span < 0.05
              ? 12.0
              : span < 0.2
                  ? 10.0
                  : 8.0;
      mapController.move(center, zoom);
    });
  }

  Future<void> _showTrackDetails(Track track) async {
    final startedAt = track.startedAt;
    final endedAt = track.endedAt;
    final displayName = track.name.isEmpty
        ? AppText.of(context, 'تسجيل جارٍ')
        : track.name;
    final startText = _formatTrackStamp(startedAt);
    final endText = endedAt == null
        ? AppText.of(context, 'حتى الآن')
        : _formatTrackStamp(endedAt);
    final duration = (endedAt ?? DateTime.now()).difference(startedAt);
    final canHide = _displayedTrack?.id == track.id &&
        _trackService.activeTrack?.id != track.id;

    await showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (dialogContext) {
        final isArabic =
            Localizations.localeOf(dialogContext).languageCode == 'ar';
        return Directionality(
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
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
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
                          child: Icon(
                            Icons.route_outlined,
                            size: 32,
                            color: Color(track.colorValue),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          displayName,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF2F3A44),
                          ),
                        ),
                        const SizedBox(height: 12),
                        _detailValueCard(
                          AppText.of(dialogContext, 'من'),
                          startText,
                        ),
                        const SizedBox(height: 8),
                        _detailValueCard(
                          AppText.of(dialogContext, 'إلى'),
                          endText,
                        ),
                        const SizedBox(height: 8),
                        _detailValueCard(
                          AppText.of(dialogContext, 'المدة'),
                          _formatTrackDuration(duration),
                        ),
                        const SizedBox(height: 8),
                        _detailValueCard(
                          AppText.of(dialogContext, 'عدد النقاط'),
                          track.points.length.toString(),
                        ),
                        const SizedBox(height: 16),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Row(
                            children: [
                              if (canHide) ...[
                                Expanded(
                                  child: SizedBox(
                                    height: 48,
                                    child: OutlinedButton(
                                      onPressed: () {
                                        setState(() => _displayedTrack = null);
                                        Navigator.of(dialogContext).pop();
                                      },
                                      child: Text(
                                        AppText.of(
                                          dialogContext,
                                          'إخفاء المسار',
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                              ],
                              Expanded(
                                child: SizedBox(
                                  height: 48,
                                  child: ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor:
                                          const Color(0xFF2F3A44),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    onPressed: () =>
                                        Navigator.of(dialogContext).pop(),
                                    child: Text(
                                      AppText.of(dialogContext, 'إغلاق'),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w900,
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
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _detailValueCard(
    String label,
    String value, {
    TextDirection valueDirection = TextDirection.ltr,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F2F2),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              color: Colors.black54,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Directionality(
            textDirection: valueDirection,
            child: Text(
              value,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                color: Color(0xFF2F3A44),
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showWaypointDetails(Waypoint waypoint) async {
    final isArabic =
        Localizations.localeOf(context).languageCode == 'ar';
    final createdAt = waypoint.createdAt;
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (dialogContext) => Directionality(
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
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GestureDetector(
                        onTap: () {
                          Navigator.of(dialogContext).pop();
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted) {
                              unawaited(_chooseWaypointMark(waypoint));
                            }
                          });
                        },
                        child: Container(
                          width: 62,
                          height: 62,
                          decoration: const BoxDecoration(
                            color: Color(0xFFDDE3E8),
                            shape: BoxShape.circle,
                          ),
                          child: waypoint.markType == null
                              ? const Icon(
                                  Icons.flag,
                                  size: 32,
                                  color: Color(0xFF2F3A44),
                                )
                              : MarkIcon(
                                  waypoint.markType!,
                                  size: 42,
                                ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        waypoint.name,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF2F3A44),
                        ),
                      ),
                      const SizedBox(height: 12),
                      _detailValueCard(
                        AppText.of(dialogContext, 'الإحداثيات'),
                        '${formatCoordinate(
                          waypoint.latitude,
                          latitude: true,
                          format: _settingsController.settings.coordinateFormat,
                        )}\n${formatCoordinate(
                          waypoint.longitude,
                          latitude: false,
                          format: _settingsController.settings.coordinateFormat,
                        )}',
                      ),
                      const SizedBox(height: 8),
                      _detailValueCard(
                        AppText.of(dialogContext, 'تاريخ ووقت الحفظ'),
                        createdAt == null
                            ? '—'
                            : _formatTrackStamp(createdAt),
                      ),
                      if (waypoint.note.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        _detailValueCard(
                          AppText.of(dialogContext, 'ملاحظة'),
                          waypoint.note,
                          valueDirection:
                              isArabic ? TextDirection.rtl : TextDirection.ltr,
                        ),
                      ],
                      const SizedBox(height: 16),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Row(
                          children: [
                            Expanded(
                              child: SizedBox(
                                height: 48,
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF7A8A99),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  onPressed: () async {
                                    await _selectDestination(waypoint);
                                    if (dialogContext.mounted) {
                                      Navigator.of(dialogContext).pop();
                                    }
                                  },
                                  child: Text(
                                    AppText.of(dialogContext, 'الذهاب إلى'),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: SizedBox(
                                height: 48,
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF2F3A44),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  onPressed: () =>
                                      Navigator.of(dialogContext).pop(),
                                  child: Text(
                                    AppText.of(dialogContext, 'إغلاق'),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w900,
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

  Future<Waypoint?> _changeWaypointMark(Waypoint waypoint) async {
    final selected = await showMarkPicker(context);
    if (!mounted || selected == null) return null;

    final updatedWaypoint = Waypoint(
      id: waypoint.id,
      name: waypoint.name,
      latitude: waypoint.latitude,
      longitude: waypoint.longitude,
      note: waypoint.note,
      createdAt: waypoint.createdAt,
      markType: selected,
    );
    final updatedWaypoints = waypoints
        .map((item) => item.id == waypoint.id ? updatedWaypoint : item)
        .toList();

    try {
      await _pointsService.save(
        waypoints: updatedWaypoints,
        selectedDestinationId: _selectedWaypointId,
      );
      if (!mounted) return null;
      setState(() => waypoints = updatedWaypoints);
      return updatedWaypoint;
    } catch (error, stackTrace) {
      debugPrint('Unable to update waypoint marker: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppText.of(context, 'تعذّر حفظ الموقع في الهاتف')),
          ),
        );
      }
      return null;
    }
  }

  Future<void> _chooseWaypointMark(Waypoint waypoint) async {
    await _changeWaypointMark(waypoint);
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

  String _formatTargetBearing() {
    final bearing = _targetBearing;
    if (currentPos == null ||
        destinationPos == null ||
        bearing == null ||
        !bearing.isFinite) {
      return '—';
    }
    final normalized = (bearing % 360 + 360) % 360;
    final degrees = normalized.round() % 360;
    return '$degrees°';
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
      case 'الوجهة':
        return _formatTargetBearing();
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
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => GeneralPage(
              settingsController: _settingsController,
              onOpenWaypoints: _openLocationsPage,
              onOpenTracks: _openTracksPage,
              onOpenCompass: _openCompass,
              onOpenMap: _openMap,
            ),
          ),
        )
        .then((_) {});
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
          onChangeMark: _changeWaypointMark,
        ),
      ),
    );
  }


  Future<void> _openTracksPage() async {
    try {
      await _tracksReady;
    } catch (_) {
      if (!mounted) return;
    }
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TracksPage(
          trackService: _trackService,
          onShowOnMap: _showSavedTrackOnMap,
        ),
      ),
    );
  }

  Widget _buildCompassBody() {
    return CompassPage(
      heading: heading,
      targetBearing: _targetBearing,
      currentLatitude: currentPos?.latitude,
      currentLongitude: currentPos?.longitude,
      gpsStatus: _gpsStatus,
      satellitesInUse: _satelliteService.satelliteCount.value,
      gpsAccuracyMeters: gpsAccuracyMeters,
      targetName: _selectedDestinationName,
      fields: _fields,
      valueForField: _fieldValue,
      onFieldChanged: (index, value) {
        final updatedFields = List<String>.of(_fields);
        if (index < 0 || index >= updatedFields.length) return;
        updatedFields[index] = value;
        unawaited(_settingsController.setCompassFields(updatedFields));
      },
      compassStyle: _settingsController.settings.compassStyle,
      onCompassStyleChanged: (style) {
        unawaited(_settingsController.setCompassStyle(style));
      },
      onGpsStatusTap: _onGpsStatusTap,
      onPage: _openMap,
      onMenu: _openGeneralPage,
      onGoto: _openLocationsPage,
      onMark: _addPoint,
      onUserTap: _openAccountSheet,
    );
  }

  Widget _buildMapBody() {
    return MapPage(
      mapController: mapController,
      currentPos: currentPos,
      destinationPos: destinationPos,
      waypoints: waypoints,
      activeTrack: _trackService.activeTrack,
      displayedTrack: _displayedTrack,
      isTracking: _trackService.isRecording,
      trackColorValue: _trackService.selectedColorValue,
      onToggleTrack: () => unawaited(_toggleTrackRecording()),
      onTrackColorChanged: (value) => unawaited(_setTrackColor(value)),
      onTrackTap: (track) => unawaited(_showTrackDetails(track)),
      onWaypointTap: (waypoint) => unawaited(_showWaypointDetails(waypoint)),
      onWaypointMarkTap: (waypoint) => unawaited(_chooseWaypointMark(waypoint)),
      heading: heading,
      satellitesInUse: _satelliteService.satelliteCount.value,
      gpsAccuracyMeters: gpsAccuracyMeters,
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
      onUserTap: _openAccountSheet,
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


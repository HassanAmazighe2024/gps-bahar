import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:maplibre/maplibre.dart' as ml;
import 'package:latlong2/latlong.dart' hide Path;

import '../models/mark_type.dart';
import '../models/track.dart';
import '../models/waypoint.dart';
import '../pages/compass_page.dart';
import '../pages/general_page.dart';
import '../pages/locations_page.dart';
import '../pages/map_page.dart';
import '../pages/offline_maps_page.dart';
import '../pages/tracks_page.dart';
import '../services/account_sync_controller.dart';
import '../services/app_settings_service.dart';
import '../services/downloads_backup_service.dart';
import '../services/navigation_export_service.dart';
import '../services/points_service.dart';
import '../services/track_service.dart';
import '../utils/app_text.dart';
import '../utils/coordinate_formatter.dart';
import '../utils/distance_formatter.dart';
import '../utils/navigation_utils.dart';
import '../widgets/map_markers/mark_icon.dart';
import '../widgets/account_sheet.dart';
import '../widgets/map_markers/mark_picker.dart';
import 'home_controller.dart';

class _WaypointSaveDetails {
  const _WaypointSaveDetails({
    required this.name,
    required this.note,
    required this.position,
    required this.createdAt,
    required this.setAsDestination,
    this.markType,
  });

  final String name;
  final String note;
  final LatLng position;
  final DateTime createdAt;
  final bool setAsDestination;
  final MarkType? markType;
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
  ml.MapController? _mapController;
  ml.CameraUpdate? _pendingMapCameraUpdate;
  ml.CameraPosition? _savedMapCamera;
  ml.GeoBox? _visibleMapBounds;
  AppSettingsController get _settingsController => widget.settingsController;
  final DownloadsBackupService _downloadsBackupService =
      DownloadsBackupService();
  final NavigationExportService _navigationExportService =
      NavigationExportService();
  late final PointsService _pointsService = PointsService(
    onLocalChanged: _onWaypointsChanged,
  );
  late final TrackService _trackService = TrackService(
    onLocalChanged: _onTracksChanged,
  );
  late final HomeController _homeController =
      HomeController(trackService: _trackService);
  late final Listenable _mapLiveUpdates = Listenable.merge([
    _homeController.liveRevision,
    _trackService,
  ]);
  int _lastAccountRestoreRevision = 0;
  Track? _displayedTrack;
  late Future<void> _tracksReady;
  List<Waypoint> waypoints = [];
  String? _selectedWaypointId;
  late Future<void> _waypointsReady;
  bool _showCompass = true;
  bool _downloadsPromptInProgress = false;
  Timer? _arrivalTimeRefreshTimer;

  ValueNotifier<LatLng?> get _currentPositionNotifier =>
      _homeController.currentPositionNotifier;
  LatLng? get currentPos => _homeController.currentPos;
  DateTime? get currentPosTimestamp => _homeController.currentPosTimestamp;
  LatLng? get destinationPos => _homeController.destinationPos;
  double? get _targetBearing => _homeController.targetBearing;
  double get speed => _homeController.speed;
  double? get gpsAccuracyMeters => _homeController.gpsAccuracyMeters;
  double get heading => _homeController.heading;
  double get distanceToDestination => _homeController.distanceToDestination;
  String get _gpsStatus => _homeController.gpsStatus;

  List<String> get _fields => _settingsController.settings.compassFields;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _settingsController.addListener(_onSettingsChanged);
    widget.accountController.addListener(_onAccountSyncChanged);
    _lastAccountRestoreRevision = widget.accountController.restoreRevision;
    _trackService.addListener(_onTrackServiceChanged);
    _tracksReady = _loadTracks();
    _waypointsReady = _loadWaypoints();
    _arrivalTimeRefreshTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) {
        if (mounted &&
            _homeController.isAppActive &&
            _showCompass &&
            (_fields.contains('وقت الوصول') || _fields.contains('الوقت'))) {
          setState(() {});
        }
      },
    );
    _homeController.start();
  }

  Future<void> _onWaypointsChanged() async {
    await widget.accountController.markLocalDataChanged('waypoints');
    // Ask only after a real saved-data action, not while the GPS permission
    // dialog may still be open during first launch.
    unawaited(_handleDownloadsBackupAfterSave('gps_bahar_points.json'));
  }

  Future<void> _onTracksChanged() async {
    await widget.accountController.markLocalDataChanged('tracks');
    // Never put public-storage I/O on the active GPS sample/journal path.
    unawaited(_handleDownloadsBackupAfterSave('gps_bahar_tracks.json'));
  }

  Future<void> _handleDownloadsBackupAfterSave(String fileName) async {
    try {
      if (!await _downloadsBackupService.isEnabled() &&
          !await _downloadsBackupService.wasDeclined()) {
        await _maybeOfferDownloadsBackup();
        return; // Enabling the backup exports both existing snapshots.
      }
      await _tryExportDownloadsFile(fileName);
    } catch (error, stackTrace) {
      debugPrint('Unable to schedule Downloads backup: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  Future<void> _tryExportDownloadsFile(String fileName) async {
    try {
      await _downloadsBackupService.exportFile(fileName);
    } catch (error, stackTrace) {
      debugPrint('Unable to update Downloads backup for $fileName: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  Future<bool> _tryExportAllDownloads() async {
    try {
      await _downloadsBackupService.exportAll();
      return true;
    } catch (error, stackTrace) {
      debugPrint('Unable to update GPS Bahar Downloads backup: $error');
      debugPrintStack(stackTrace: stackTrace);
      return false;
    }
  }

  Future<bool> _showDownloadsBackupPrompt() async {
    if (!mounted) return false;
    return await showDialog<bool>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              title: Text(AppText.of(
                context,
                'حفظ نسخة في التنزيلات',
              )),
              content: Text(AppText.of(
                context,
                'سينشئ التطبيق مجلداً باسم GPS Bahar داخل Downloads ويحفظ فيه نسخة من المواقع والمسارات المكتملة. يبقى تسجيل المسار الجاري داخل مساحة التطبيق حتى إيقافه لحماية التسجيل واستعادته بعد الانقطاع.',
              )),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: Text(AppText.of(context, 'لاحقاً')),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: Text(AppText.of(context, 'السماح')),
                ),
              ],
            ),
          ) ??
          false;
  }

  Future<void> _enableDownloadsBackup() async {
    try {
      await _downloadsBackupService.enable();
      await Future.wait([_waypointsReady, _tracksReady]);
      await _downloadsBackupService.exportAll();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppText.of(
            context,
            'تم تفعيل النسخة الاحتياطية في Downloads/GPS Bahar',
          )),
        ),
      );
    } catch (error, stackTrace) {
      debugPrint('Unable to enable Downloads backup: $error');
      debugPrintStack(stackTrace: stackTrace);
      await _downloadsBackupService.markDeclined();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppText.of(
            context,
            'تعذر تفعيل الحفظ في التنزيلات؛ بيانات التطبيق الأصلية لم تتغير',
          )),
        ),
      );
    }
  }

  Future<void> _maybeOfferDownloadsBackup() async {
    if (_downloadsPromptInProgress) return;
    _downloadsPromptInProgress = true;
    try {
      if (await _downloadsBackupService.isEnabled() ||
          await _downloadsBackupService.wasDeclined() ||
          !mounted) {
        return;
      }
      final accepted = await _showDownloadsBackupPrompt();
      if (!mounted) return;
      if (accepted) {
        await _enableDownloadsBackup();
      } else {
        await _downloadsBackupService.markDeclined();
      }
    } catch (error, stackTrace) {
      debugPrint('Unable to offer Downloads backup: $error');
      debugPrintStack(stackTrace: stackTrace);
    } finally {
      _downloadsPromptInProgress = false;
    }
  }

  Future<void> _exportDataToDownloads() async {
    if (_downloadsPromptInProgress) return;
    _downloadsPromptInProgress = true;
    try {
      await Future.wait([_waypointsReady, _tracksReady]);
      // Wait for completed-track writes before building the export. The active
      // append-only recording journal is deliberately not part of the export.
      await _trackService.flush();
      await _navigationExportService.exportToDownloads();
      if (!mounted) return;
      final isArabic = Localizations.localeOf(context).languageCode == 'ar';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isArabic
                ? 'تم تصدير ملفي JSON وGPX إلى Downloads/GPS Bahar'
                : 'JSON and GPX files exported to Downloads/GPS Bahar',
          ),
        ),
      );
    } catch (error, stackTrace) {
      debugPrint('Unable to export GPS Bahar JSON and GPX files: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      final isArabic = Localizations.localeOf(context).languageCode == 'ar';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isArabic
                ? 'تعذّر تصدير JSON وGPX؛ بقيت البيانات الأصلية دون تغيير'
                : 'Could not export JSON and GPX; original app data was not changed',
          ),
        ),
      );
    } finally {
      _downloadsPromptInProgress = false;
    }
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
    await _tryExportAllDownloads();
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
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _homeController.handleAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      unawaited(_settingsController.applyBrightness());
      unawaited(widget.accountController.syncIfEnabled());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _arrivalTimeRefreshTimer?.cancel();
    _settingsController.removeListener(_onSettingsChanged);
    widget.accountController.removeListener(_onAccountSyncChanged);
    _trackService.removeListener(_onTrackServiceChanged);
    _homeController.dispose();
    unawaited(_trackService.flush());
    _trackService.dispose();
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
      _homeController.setDestination(nextDestination, notify: false);
      setState(() {
        waypoints = List<Waypoint>.of(saved.waypoints);
        _selectedWaypointId = selected?.id;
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
    await _settingsController.ready;
    if (!mounted) return null;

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
    final coordinateFormat = _settingsController.settings.coordinateFormat;
    final initialLatitudeText = formatCoordinate(
      position.latitude,
      latitude: true,
      format: coordinateFormat,
    );
    final initialLongitudeText = formatCoordinate(
      position.longitude,
      latitude: false,
      format: coordinateFormat,
    );
    final latitudeController = TextEditingController(
      text: initialLatitudeText,
    );
    final longitudeController = TextEditingController(
      text: initialLongitudeText,
    );
    final capturedAt = DateTime.now();
    MarkType? selectedMarkType = _settingsController.settings.lastMarkType;
    Future<void> lastMarkTypeSave = Future<void>.value();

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
        String? coordinateValidationError;

        LatLng? readEditedPosition(StateSetter setDialogState) {
          final latitudeText = latitudeController.text.trim();
          final longitudeText = longitudeController.text.trim();
          final latitude = latitudeText == initialLatitudeText
              ? position.latitude
              : parseCoordinate(latitudeText, latitude: true);
          final longitude = longitudeText == initialLongitudeText
              ? position.longitude
              : parseCoordinate(longitudeText, latitude: false);
          if (latitude == null ||
              longitude == null ||
              !latitude.isFinite ||
              !longitude.isFinite ||
              latitude < -90 ||
              latitude > 90 ||
              longitude < -180 ||
              longitude > 180) {
            setDialogState(() {
              coordinateValidationError = AppText.of(
                context,
                'إحداثيات غير صحيحة؛ خط العرض بين -90 و90 وخط الطول بين -180 و180',
              );
            });
            return null;
          }

          setDialogState(() {
            coordinateValidationError = null;
          });
          return LatLng(latitude, longitude);
        }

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
                            MarkPickerButton(
                              markType: selectedMarkType,
                              onSelected: (markType) {
                                setDialogState(() {
                                  selectedMarkType = markType;
                                });
                                lastMarkTypeSave =
                                    _settingsController.setLastMarkType(markType);
                              },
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
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF2F2F2),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Column(
                                children: [
                                  TextField(
                                    controller: latitudeController,
                                    keyboardType: TextInputType.text,
                                    textAlign: TextAlign.center,
                                    textDirection: TextDirection.ltr,
                                    decoration: InputDecoration(
                                      labelText: AppText.of(context, 'خط العرض'),
                                      hintText: formatCoordinate(
                                        24.123456,
                                        latitude: true,
                                        format: coordinateFormat,
                                      ),
                                      isDense: true,
                                      border: InputBorder.none,
                                      contentPadding: const EdgeInsets.symmetric(
                                        vertical: 8,
                                      ),
                                    ),
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -0.5,
                                    ),
                                  ),
                                  const Divider(height: 1),
                                  TextField(
                                    controller: longitudeController,
                                    keyboardType: TextInputType.text,
                                    textAlign: TextAlign.center,
                                    textDirection: TextDirection.ltr,
                                    decoration: InputDecoration(
                                      labelText: AppText.of(context, 'خط الطول'),
                                      hintText: formatCoordinate(
                                        -15.123456,
                                        latitude: false,
                                        format: coordinateFormat,
                                      ),
                                      isDense: true,
                                      border: InputBorder.none,
                                      contentPadding: const EdgeInsets.symmetric(
                                        vertical: 8,
                                      ),
                                    ),
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -0.5,
                                    ),
                                  ),
                                  if (coordinateValidationError != null) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      coordinateValidationError!,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: Color(0xFFB3261E),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ],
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
                                        final editedPosition =
                                            readEditedPosition(setDialogState);
                                        if (editedPosition == null) return;
                                        Navigator.of(dialogContext).pop(
                                          _WaypointSaveDetails(
                                            name: name,
                                            note: noteController.text.trim(),
                                            position: editedPosition,
                                            createdAt: capturedAt,
                                            setAsDestination: true,
                                            markType: selectedMarkType,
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
                                        final editedPosition =
                                            readEditedPosition(setDialogState);
                                        if (editedPosition == null) return;
                                        Navigator.of(dialogContext).pop(
                                          _WaypointSaveDetails(
                                            name: name,
                                            note: noteController.text.trim(),
                                            position: editedPosition,
                                            createdAt: capturedAt,
                                            setAsDestination: false,
                                            markType: selectedMarkType,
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

    await lastMarkTypeSave;
    nameController.dispose();
    noteController.dispose();
    latitudeController.dispose();
    longitudeController.dispose();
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
      _moveMapCamera(center, zoom);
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
      latitude: details.position.latitude,
      longitude: details.position.longitude,
      note: details.note,
      createdAt: details.createdAt,
      markType: details.markType,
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

      if (details.setAsDestination) {
        _homeController.setDestination(details.position, notify: false);
      }
      setState(() {
        waypoints = updatedWaypoints;
        if (details.setAsDestination) {
          _selectedWaypointId = waypoint.id;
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
    await _settingsController.ready;
    if (!mounted) return null;

    final selected = await showMarkPicker(context);
    if (!mounted || selected == null) return null;
    await _settingsController.setLastMarkType(selected);
    if (!mounted) return null;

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
    _homeController.setDestination(position, notify: false);
    setState(() {
      _selectedWaypointId = waypoint.id;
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

    if (updatedDestinationId == null) {
      _homeController.setDestination(null, notify: false);
    }
    setState(() {
      waypoints = updatedWaypoints;
      _selectedWaypointId = updatedDestinationId;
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

  void _onMapCameraChanged(ml.CameraPosition camera) {
    _savedMapCamera = camera;
  }

  void _onVisibleMapBoundsChanged(ml.GeoBox? bounds) {
    if (bounds != null) _visibleMapBounds = bounds;
  }

  void _onMapControllerChanged(ml.MapController? controller) {
    if (controller == null) {
      final lastCamera = _mapController?.camera;
      if (lastCamera != null) _savedMapCamera = lastCamera;
      _mapController = null;
      _visibleMapBounds = null;
      return;
    }

    _mapController = controller;
    final initialCamera = controller.camera;
    if (initialCamera != null) _savedMapCamera = initialCamera;

    final pending = _pendingMapCameraUpdate;
    if (pending == null) return;
    _pendingMapCameraUpdate = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !identical(_mapController, controller)) return;
      unawaited(controller.moveCamera(pending));
    });
  }

  void _moveMapCamera(LatLng center, double zoom) {
    final update = ml.CameraUpdate.position(
      center: ml.Geographic(
        lon: center.longitude,
        lat: center.latitude,
      ),
      zoom: zoom,
    );
    final controller = _mapController;
    if (controller == null || controller.camera == null) {
      _pendingMapCameraUpdate = update;
      return;
    }
    unawaited(controller.moveCamera(update));
  }

  ml.GeoBox? _readVisibleMapBounds() {
    // MapPage computes the four actual clipped viewport corners after inverting
    // MapPerspectiveSurface's transform; controller.getVisibleBounds() would
    // include the off-screen overscan area.
    return _visibleMapBounds;
  }

  void _openOfflineMapsPage() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OfflineMapsPage(
          readVisibleMapBounds: _readVisibleMapBounds,
        ),
      ),
    );
  }

  void _openGeneralPage() {
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => GeneralPage(
              settingsController: _settingsController,
              onOpenWaypoints: _openLocationsPage,
              onOpenTracks: _openTracksPage,
              onExportData: _exportDataToDownloads,
              onOpenCompass: _openCompass,
              onOpenMap: _openMap,
              onOpenOfflineMaps: _openOfflineMapsPage,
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
      satellitesInUse: _homeController.satelliteCount.value,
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
      onGpsStatusTap: _homeController.onGpsStatusTap,
      onPage: _openMap,
      onMenu: _openGeneralPage,
      onGoto: _openLocationsPage,
      onMark: _addPoint,
      onUserTap: _openAccountSheet,
    );
  }

  MapPageLiveState _mapLiveState() => MapPageLiveState(
        currentPos: currentPos,
        destinationPos: destinationPos,
        heading: heading,
        satellitesInUse: _homeController.satelliteCount.value,
        gpsAccuracyMeters: gpsAccuracyMeters,
        activeTrack: _trackService.activeTrack,
        displayedTrack: _displayedTrack,
        isTracking: _trackService.isRecording,
        trackColorValue: _trackService.selectedColorValue,
      );

  Widget _buildMapBody() {
    return MapPage(
      onMapControllerChanged: _onMapControllerChanged,
      initialCamera: _savedMapCamera,
      onMapCameraChanged: _onMapCameraChanged,
      onVisibleMapBoundsChanged: _onVisibleMapBoundsChanged,
      liveUpdates: _mapLiveUpdates,
      liveState: _mapLiveState,
      waypoints: waypoints,
      onToggleTrack: () => unawaited(_toggleTrackRecording()),
      onTrackColorChanged: (value) => unawaited(_setTrackColor(value)),
      onTrackTap: (track) => unawaited(_showTrackDetails(track)),
      onWaypointTap: (waypoint) => unawaited(_showWaypointDetails(waypoint)),
      coordinateFormat: _settingsController.settings.coordinateFormat,
      valueForField: _mapFieldValue,
      onMapLongPress: (position) => unawaited(_saveWaypoint(position)),
      onPage: _openCompass,
      onMenu: _openGeneralPage,
      onGoto: _openLocationsPage,
      onMark: _addPoint,
      onMyLocation: () {
        final position = currentPos;
        if (position != null) {
          _moveMapCamera(position, 13);
        } else {
          _homeController.onGpsStatusTap();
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
      return AnimatedBuilder(
        animation: _homeController.liveRevision,
        builder: (context, child) => GestureDetector(
          onHorizontalDragEnd: _handlePageSwipe,
          child: _buildCompassBody(),
        ),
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


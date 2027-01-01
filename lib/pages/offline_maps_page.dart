import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:maplibre/maplibre.dart' as ml;

import '../services/map_offline_service.dart';
import '../utils/app_text.dart';

typedef VisibleMapBoundsReader = ml.GeoBox? Function();

class OfflineMapsPage extends StatefulWidget {
  const OfflineMapsPage({
    super.key,
    required this.readVisibleMapBounds,
  });

  final VisibleMapBoundsReader readVisibleMapBounds;

  @override
  State<OfflineMapsPage> createState() => _OfflineMapsPageState();
}

class _OfflineMapsPageState extends State<OfflineMapsPage> {
  final MapOfflineService _service = MapOfflineService();
  StreamSubscription<ml.DownloadProgress>? _downloadSubscription;
  List<ml.OfflineRegion> _regions = const [];
  final Map<int, ml.OfflineRegionStatus> _statuses = {};
  final Map<int, ml.OfflineRegionExpiry> _expiries = {};
  bool _loading = true;
  bool _downloading = false;
  int? _activeRegionId;
  double? _progress;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_loadRegions());
  }

  @override
  void dispose() {
    unawaited(_disposeResources());
    super.dispose();
  }

  Future<void> _disposeResources() async {
    try {
      await _downloadSubscription?.cancel();
    } finally {
      await _service.dispose();
    }
  }

  Future<void> _loadRegions({bool clearError = true}) async {
    if (mounted) setState(() => _loading = true);
    try {
      final regions = await _service.listRegions();
      final statuses = <int, ml.OfflineRegionStatus>{};
      final expiries = <int, ml.OfflineRegionExpiry>{};
      for (final region in regions) {
        try {
          statuses[region.id] = await _service.getRegionStatus(region.id);
        } catch (_) {
          // Keep the region listed when its status is temporarily unavailable.
        }
        try {
          expiries[region.id] =
              await _service.getRegionExpiry(region.id);
        } catch (_) {
          // Expiry is advisory; a missing value must not hide the saved map.
        }
      }
      if (!mounted) return;
      setState(() {
        _regions = regions;
        _statuses
          ..clear()
          ..addAll(statuses);
        _expiries
          ..clear()
          ..addAll(expiries);
        _loading = false;
        if (clearError) _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error is UnsupportedError
            ? AppText.of(context, 'تنزيل الخرائط غير مدعوم على هذا الجهاز')
            : AppText.of(context, 'تعذّر تحميل الخرائط المحفوظة');
      });
    }
  }

  void _message(String arabic) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppText.of(context, arabic))),
    );
  }

  bool _isAcceptableArea(ml.GeoBox bounds) {
    final latSpan = bounds.north - bounds.south;
    final lonSpan = bounds.east >= bounds.west
        ? bounds.east - bounds.west
        : (180 - bounds.west) + (bounds.east + 180);
    // A small viewport prevents accidental country-scale downloads.
    return latSpan.isFinite &&
        lonSpan.isFinite &&
        latSpan > 0 &&
        lonSpan > 0 &&
        latSpan <= 0.20 &&
        lonSpan <= 0.20;
  }

  String _newRegionName() {
    final now = DateTime.now();
    String two(int value) => value.toString().padLeft(2, '0');
    return '${AppText.of(context, 'منطقة الخريطة')} '
        '${now.year}-${two(now.month)}-${two(now.day)} '
        '${two(now.hour)}:${two(now.minute)}';
  }

  Future<void> _downloadVisibleArea() async {
    if (_downloading) return;
    final bounds = widget.readVisibleMapBounds();
    if (bounds == null) {
      _message('افتح الخريطة أولاً، ثم حرّكها إلى المنطقة المطلوبة قبل التنزيل');
      return;
    }
    if (!_isAcceptableArea(bounds)) {
      _message('المنطقة واسعة جداً؛ كبّر الخريطة على منطقة أصغر ثم حاول مجدداً');
      return;
    }

    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(AppText.of(context, 'تنزيل المنطقة الظاهرة')),
        content: Text(
          AppText.of(
            context,
            'سيتم تنزيل بيانات Seamap للمنطقة الظاهرة حالياً بمستويات تكبير من 8 إلى 14. يلزم اتصال بالإنترنت ومساحة تخزين كافية.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(AppText.of(context, 'إلغاء')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(AppText.of(context, 'تنزيل')),
          ),
        ],
      ),
    );
    if (accepted != true || !mounted) return;

    setState(() {
      _downloading = true;
      _activeRegionId = null;
      _progress = null;
      _error = null;
    });
    try {
      final stream = await _service.downloadRegion(
        bounds: bounds,
        name: _newRegionName(),
      );
      if (!mounted) return;
      _watch(stream);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _error = error.toString();
      });
    }
  }

  Future<void> _resume(int regionId) async {
    if (_downloading) return;
    setState(() {
      _downloading = true;
      _activeRegionId = regionId;
      final status = _statuses[regionId];
      _progress = status?.complete == true ? null : status?.progress;
      _error = null;
    });
    try {
      final stream = await _service.resumeRegion(regionId);
      if (!mounted) return;
      _watch(stream);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _error = error.toString();
      });
    }
  }

  void _watch(Stream<ml.DownloadProgress> stream) {
    _downloadSubscription?.cancel();
    _downloadSubscription = stream.listen(
      (update) {
        if (!mounted) return;
        setState(() {
          _activeRegionId = update.region.id;
          _progress = update.progress;
          _downloading = !update.downloadCompleted;
        });
        if (update.downloadCompleted) unawaited(_loadRegions());
      },
      onError: (Object error, StackTrace stackTrace) {
        if (!mounted) return;
        setState(() {
          _downloading = false;
          _error = AppText.of(context, 'تعذّر تنزيل الخريطة');
        });
        unawaited(_loadRegions(clearError: false));
      },
      onDone: () {
        if (!mounted) return;
        setState(() => _downloading = false);
        unawaited(_loadRegions());
      },
    );
  }

  Future<void> _pause() async {
    final subscription = _downloadSubscription;
    if (subscription == null) return;
    // Cancelling MapLibre's download stream pauses the region; it can be resumed.
    await subscription.cancel();
    if (!mounted) return;
    setState(() => _downloading = false);
    _message('تم إيقاف التنزيل مؤقتاً ويمكن استكماله لاحقاً');
    unawaited(_loadRegions());
  }

  Future<void> _delete(ml.OfflineRegion region) async {
    if (_downloading && _activeRegionId == region.id) {
      _message('أوقف التنزيل مؤقتاً قبل حذف هذه المنطقة');
      return;
    }
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(AppText.of(context, 'حذف المنطقة المحفوظة')),
        content: Text(
          AppText.of(context, 'هل تريد حذف بيانات هذه المنطقة من الهاتف؟'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(AppText.of(context, 'إلغاء')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(AppText.of(context, 'حذف')),
          ),
        ],
      ),
    );
    if (accepted != true) return;
    try {
      await _service.deleteRegion(region.id);
      await _loadRegions();
    } catch (_) {
      _message('تعذّر حذف المنطقة المحفوظة');
    }
  }

  String _size(int bytes) {
    if (bytes < 1024) return '${bytes} B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  String _expiryText(int regionId) {
    final expiry = _expiries[regionId];
    final usableUntil = expiry?.usableOfflineUntil;
    if (expiry == null) {
      return AppText.of(context, 'تعذّر التحقق من صلاحية العمل دون اتصال');
    }
    if (usableUntil == null) {
      return AppText.of(context, 'لا يوجد تاريخ انتهاء صلاحية لموارد المنطقة');
    }
    final local = usableUntil.toLocal();
    final date = '${local.year}-'
        '${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')}';
    if (!usableUntil.isAfter(DateTime.now())) {
      return AppText.of(context, 'قد تحتاج المنطقة إلى تحديث قبل استعمالها دون اتصال');
    }
    return '${AppText.of(context, 'صالحة دون اتصال حتى')} $date';
  }

  Widget _regionCard(ml.OfflineRegion region) {
    final status = _statuses[region.id];
    final complete = status?.complete ?? false;
    final name = region.metadata['name'];
    final title = name is String && name.isNotEmpty
        ? name
        : '${AppText.of(context, 'منطقة محفوظة')} #${region.id}';
    final isActiveDownload = _downloading && _activeRegionId == region.id;
    final progress = isActiveDownload ? _progress : status?.progress;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.map_outlined, color: Color(0xFF526779)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  tooltip: AppText.of(context, 'حذف'),
                  onPressed: _downloading && _activeRegionId == region.id
                      ? null
                      : () => _delete(region),
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
            Text(
              '${AppText.of(context, 'مستويات التكبير')}: '
                  '${region.definition.minZoom.toStringAsFixed(0)}–'
                  '${region.definition.maxZoom.toStringAsFixed(0)}   •   '
                  '${_size(status?.completedResourceSize ?? 0)}',
              textDirection: TextDirection.ltr,
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
            const SizedBox(height: 3),
            Text(
              _expiryText(region.id),
              style: TextStyle(
                fontSize: 11,
                color: _expiries[region.id]?.usableOfflineUntil != null &&
                        !_expiries[region.id]!.usableOfflineUntil!
                            .isAfter(DateTime.now())
                    ? Colors.deepOrange
                    : Colors.black54,
              ),
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: complete ? 1 : progress,
              minHeight: 5,
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _downloading && _activeRegionId == region.id
                        ? AppText.of(
                            context,
                            complete ? 'جارٍ تحديث البيانات' : 'جارٍ الاستكمال',
                          )
                        : complete
                            ? AppText.of(context, 'مكتملة')
                            : AppText.of(context, 'غير مكتملة'),
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                if (!_downloading && status != null)
                  TextButton.icon(
                    onPressed: () => _resume(region.id),
                    icon: Icon(
                      complete ? Icons.refresh : Icons.play_arrow,
                      size: 18,
                    ),
                    label: Text(
                      AppText.of(context, complete ? 'تحديث المنطقة' : 'استكمال'),
                    ),
                  ),
                if (_downloading && _activeRegionId == region.id)
                  Text(
                    progress == null
                        ? AppText.of(
                            context,
                            complete ? 'جارٍ تحديث البيانات' : 'جارٍ التنزيل',
                          )
                        : '${(progress * 100).toStringAsFixed(0)}%',
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(fontSize: 12),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppText.of(context, 'خرائط دون اتصال')),
        backgroundColor: const Color(0xFF7A8A99),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: AppText.of(context, 'تحديث'),
            onPressed: _loading || _downloading ? null : _loadRegions,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF2F4F6),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppText.of(
                        context,
                        'احفظ مساحة من الخريطة لاستخدامها دون إنترنت',
                      ),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      AppText.of(
                        context,
                        'حرّك الخريطة وكبّرها على المنطقة المطلوبة، ثم نزّل الجزء الظاهر. تبقى المواقع والمسارات وبيانات GPS مستقلة عن هذا التخزين.',
                      ),
                      style: const TextStyle(fontSize: 12, height: 1.4),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _downloading ? null : _downloadVisibleArea,
                        icon: const Icon(Icons.download),
                        label: Text(
                          AppText.of(context, 'تنزيل المنطقة الظاهرة'),
                        ),
                      ),
                    ),
                    if (_downloading) ...[
                      const SizedBox(height: 10),
                      LinearProgressIndicator(value: _progress),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              _progress == null
                                  ? AppText.of(context, 'جارٍ التنزيل')
                                  : '${(_progress! * 100).toStringAsFixed(0)}%',
                              textDirection: TextDirection.ltr,
                              textAlign: TextAlign.end,
                            ),
                          ),
                          TextButton(
                            onPressed: _pause,
                            child: Text(AppText.of(context, 'إيقاف مؤقت')),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: const TextStyle(color: Colors.red, fontSize: 12),
                ),
              ],
              const SizedBox(height: 14),
              Text(
                AppText.of(context, 'المناطق المحفوظة'),
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 8),
              if (_loading)
                const Expanded(
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_regions.isEmpty)
                Expanded(
                  child: Center(
                    child: Text(
                      AppText.of(context, 'لا توجد مناطق محفوظة دون إنترنت'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              else
                Expanded(
                  child: ListView.builder(
                    itemCount: _regions.length,
                    itemBuilder: (context, index) =>
                        _regionCard(_regions[index]),
                  ),
                ),
              const SizedBox(height: 4),
              Text(
                AppText.of(
                  context,
                  'بيانات Seamap مساعدة للاستكشاف وليست خريطة ملاحية رسمية.',
                ),
                style: const TextStyle(fontSize: 11, color: Colors.black54),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

void main() => runApp(const GpsBaharApp());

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

class _HomePageState extends State<HomePage> {
  final MapController mapController = MapController();
  LatLng? currentPos;
  LatLng? startPos;
  List<Marker> points = [];
  double speed = 0;
  double heading = 0;
  double distanceToStart = 0;

  @override
  void initState() {
    super.initState();
    _startGps();
  }

  Future<void> _startGps() async {
    LocationPermission perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    Geolocator.getPositionStream(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.best, distanceFilter: 5),
    ).listen((Position p) {
      setState(() {
        currentPos = LatLng(p.latitude, p.longitude);
        speed = p.speed * 3.6;
        heading = p.heading;
        if (startPos != null) {
          distanceToStart = Geolocator.distanceBetween(p.latitude, p.longitude, startPos!.latitude, startPos!.longitude);
        }
      });
    });
  }

  void _setStart() {
    if (currentPos == null) return;
    setState(() {
      startPos = currentPos;
      points.add(Marker(point: startPos!, width: 60, height: 60, child: const Icon(Icons.flag, color: Colors.red, size: 40)));
    });
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم تسجيل نقطة البداية')));
  }

  void _addPoint() {
    if (currentPos == null) return;
    setState(() {
      points.add(Marker(point: currentPos!, width: 60, height: 60, child: const Icon(Icons.location_on, color: Colors.blue, size: 40)));
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('GPS Bahar - جي بي إس البحر'), backgroundColor: Colors.teal, foregroundColor: Colors.white),
      body: Stack(
        children: [
          FlutterMap(
            mapController: mapController,
            options: MapOptions(initialCenter: currentPos ?? const LatLng(29.9, -9.9), initialZoom: 13),
            children: [
              TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png'),
              MarkerLayer(markers: [
                if (currentPos != null) Marker(point: currentPos!, width: 60, height: 60, child: const Icon(Icons.navigation, color: Colors.green, size: 40)),
                ...points,
              ]),
              if (startPos != null && currentPos != null)
                PolylineLayer(polylines: [Polyline(points: [currentPos!, startPos!], color: Colors.red, strokeWidth: 3)]),
            ],
          ),
          Positioned(
            top: 10, left: 10, right: 10,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Column(children: [const Text('السرعة'), Text('${speed.toStringAsFixed(1)} km/h', style: const TextStyle(fontWeight: FontWeight.bold))]),
                    Column(children: [const Text('البعد عن البداية'), Text('${distanceToStart.toStringAsFixed(0)} m', style: const TextStyle(fontWeight: FontWeight.bold))]),
                    Column(children: [const Text('الاتجاه'), Text('${heading.toStringAsFixed(0)}°', style: const TextStyle(fontWeight: FontWeight.bold))]),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          FloatingActionButton.extended(onPressed: _setStart, label: const Text('نقطة البداية'), icon: const Icon(Icons.flag)),
          const SizedBox(height: 10),
          FloatingActionButton.extended(onPressed: _addPoint, label: const Text('سجل نقطة صيد'), icon: const Icon(Icons.add_location)),
          const SizedBox(height: 10),
          FloatingActionButton.extended(
            onPressed: () { if (startPos != null) mapController.move(startPos!, 14); },
            label: const Text('العودة للبداية'), icon: const Icon(Icons.home)),
        ],
      ),
    );
  }
}

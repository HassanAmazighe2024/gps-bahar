import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../widgets/map_info_panel.dart';

class MapPage extends StatelessWidget {
  const MapPage({
    super.key,
    required this.mapController,
    required this.currentPosition,
    required this.points,
    required this.destinationPosition,
    required this.speed,
    required this.heading,
    required this.distanceToDestination,
    required this.eta,
    required this.onMapTap,
  });

  final MapController mapController;
  final LatLng? currentPosition;
  final List<Marker> points;
  final LatLng? destinationPosition;
  final double speed;
  final double heading;
  final double distanceToDestination;
  final String eta;
  final ValueChanged<LatLng> onMapTap;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        FlutterMap(
          mapController: mapController,
          options: MapOptions(
            initialCenter: currentPosition ?? const LatLng(23.7136, -15.9355),
            initialZoom: 13,
            onTap: (tapPosition, point) => onMapTap(point),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://openstreetmap.org{z}/{x}/{y}.png',
              userAgentPackageName: 'com.bahar.gps.gps_bahar',
            ),
            MarkerLayer(
              markers: [
                if (currentPosition != null)
                  Marker(
                    point: currentPosition!,
                    width: 60,
                    height: 60,
                    child: const Icon(
                      Icons.navigation,
                      color: Colors.green,
                      size: 40,
                    ),
                  ),
                ...points.map(
                  (marker) => Marker(
                    point: marker.point,
                    width: marker.width,
                    height: marker.height,
                    child: GestureDetector(
                      onTap: () => onMapTap(marker.point),
                      child: marker.child,
                    ),
                  ),
                ),
                if (destinationPosition != null)
                  Marker(
                    point: destinationPosition!,
                    width: 52,
                    height: 52,
                    child: const Icon(Icons.flag, color: Colors.red, size: 42),
                  ),
              ],
            ),
            if (destinationPosition != null && currentPosition != null)
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: [currentPosition!, destinationPosition!],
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
          child: MapInfoPanel(
            speed: speed,
            heading: heading,
            hasDestination: destinationPosition != null,
            distanceToDestination: distanceToDestination,
            eta: eta,
          ),
        ),
      ],
    );
  }
}

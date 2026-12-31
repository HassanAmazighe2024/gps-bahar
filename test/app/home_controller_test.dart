import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'package:gps_bahar/app/home_controller.dart';
import 'package:gps_bahar/services/track_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TrackService trackService;
  late HomeController controller;

  setUp(() {
    trackService = TrackService();
    controller = HomeController(trackService: trackService);
  });

  tearDown(() {
    controller.dispose();
    trackService.dispose();
  });

  test('stores one selected destination without inventing GPS metrics', () {
    const destination = LatLng(24.0, -16.0);
    controller.setDestination(destination);
    expect(controller.destinationPos, destination);
    expect(controller.currentPos, isNull);
    expect(controller.targetBearing, isNull);
    expect(controller.distanceToDestination, 0);
  });

  test('live UI revision advances when navigation state changes', () {
    final initialRevision = controller.liveRevision.value;
    var generalNotifications = 0;
    controller.addListener(() => generalNotifications++);

    controller.setDestination(const LatLng(24.0, -16.0));

    expect(controller.liveRevision.value, initialRevision + 1);
    expect(generalNotifications, 1);
  });

  test('clearing the destination clears bearing and distance', () {
    controller.setDestination(const LatLng(24.0, -16.0));
    controller.setDestination(null);
    expect(controller.destinationPos, isNull);
    expect(controller.targetBearing, isNull);
    expect(controller.distanceToDestination, 0);
  });
}

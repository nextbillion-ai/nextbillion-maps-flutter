import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nb_maps_flutter/nb_maps_flutter.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized()
    ..framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('Android maps survive removal on the frame after resize',
      (tester) async {
    const key = String.fromEnvironment('ACCESS_KEY');
    expect(key, isNotEmpty);
    await NextBillion.initNextBillionWithTileServer(
        key, WellKnownTileServer.nbTomtom);

    for (var i = 0; i < 20; i++) {
      NextbillionMapController? map;
      final mapKey = UniqueKey();
      Widget page(double height) => MaterialApp(
            home: Scaffold(
              body: SizedBox(
                height: height,
                child: NBMap(
                  key: mapKey,
                  useHybridCompositionOverride: i.isEven ? null : true,
                  initialCameraPosition: const CameraPosition(
                      target: LatLng(37.78, -79.44), zoom: 14),
                  onMapCreated: (controller) => map = controller,
                ),
              ),
            ),
          );

      await tester.pumpWidget(page(450));
      final deadline = DateTime.now().add(const Duration(seconds: 15));
      while (map == null && DateTime.now().isBefore(deadline)) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(map, isNotNull);
      final before = tester.getSize(find.byType(NBMap));
      // No settling between the two frames. A pending VirtualDisplay resize
      // can otherwise finish before disposal and hide the engine crash.
      await tester.pumpWidget(page(240));
      final after = tester.getSize(find.byType(NBMap));
      await tester.pumpWidget(const SizedBox.shrink());
      expect(after.height, lessThan(before.height));
      expect(map!.disposed, isTrue);
      await tester.pump(const Duration(milliseconds: 150));
      debugPrint(
          'NB_RESIZE round=${i + 1} height=${before.height}->${after.height}');
    }
    await tester.pump(const Duration(milliseconds: 500));
  }, skip: !Platform.isAndroid, timeout: const Timeout(Duration(minutes: 3)));
}

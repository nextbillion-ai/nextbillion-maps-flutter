import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nb_maps_flutter/nb_maps_flutter.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized()
    ..framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('duplicate GeoJSON IDs and style reloads with location enabled',
      (tester) async {
    const key = String.fromEnvironment('ACCESS_KEY');
    expect(key, isNotEmpty);
    await NextBillion.initNextBillionWithTileServer(
        key, WellKnownTileServer.nbTomtom);
    const source = 'app-offline-regions';
    const layer = 'app-offline-regions-outline';
    const data = <String, dynamic>{
      'type': 'FeatureCollection',
      'features': [
        {
          'type': 'Feature',
          'properties': <String, dynamic>{},
          'geometry': {
            'type': 'LineString',
            'coordinates': [
              [0.0, 0.0],
              [1.0, 1.0]
            ]
          }
        }
      ]
    };
    late NextbillionMapController map;
    var loads = 0;
    await tester.pumpWidget(MaterialApp(
      home: NBMap(
        initialCameraPosition:
            const CameraPosition(target: LatLng(0, 0), zoom: 3),
        myLocationEnabled: true,
        onMapCreated: (controller) => map = controller,
        onStyleLoadedCallback: () => loads++,
      ),
    ));

    final duplicate = throwsA(isA<PlatformException>()
        .having((e) => e.code, 'code', 'MAP_ERROR')
        .having((e) => e.message, 'message', contains(source)));
    for (var i = 0; i < 3; i++) {
      final until = DateTime.now().add(const Duration(seconds: 40));
      while (loads <= i && DateTime.now().isBefore(until)) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(loads, i + 1);
      await map.addGeoJsonSource(source, data);
      await map.addLineLayer(source, layer, const LineLayerProperties());
      await expectLater(map.addGeoJsonSource(source, data), duplicate);
      await expectLater(
          map.addSource(source, const GeojsonSourceProperties(data: data)),
          duplicate);
      await map.setGeoJsonSource(source, data);
      await tester.pump(const Duration(milliseconds: 500));
      await map.removeLayer(layer);
      await map.removeSource(source);
      await map.addGeoJsonSource(source, data);
      await map.addLineLayer(source, layer, const LineLayerProperties());
      if (i < 2) {
        await map.setStyleType(
            i == 0 ? NBMapStyleType.night : NBMapStyleType.bright);
      }
    }
    await tester.pump(const Duration(seconds: 1));
    expect(loads, 3);
  });
}

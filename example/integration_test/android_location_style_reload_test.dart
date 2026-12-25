import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nb_maps_flutter/nb_maps_flutter.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized()
    ..framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  testWidgets('location layers survive global and local style reloads',
      (tester) async {
    const key = String.fromEnvironment('ACCESS_KEY');
    const cycles = int.fromEnvironment('RELOAD_CYCLES', defaultValue: 4);
    const tomtom = WellKnownTileServer.nbTomtom;
    const tiler = WellKnownTileServer.nbMapTiler;
    const route = 'nbmap-navigation-route-duration-layer';
    const source = 'route-duration-source';
    const line = 'app-offline-regions-outline';
    const data = <String, dynamic>{'type': 'FeatureCollection', 'features': []};
    const permissions = MethodChannel('nb_maps_flutter_example/permissions');
    expect(cycles.isEven && cycles > 0, isTrue,
        reason: 'RELOAD_CYCLES must include complete round trips');
    expect(key.isNotEmpty, isTrue, reason: 'Provide ACCESS_KEY');
    expect(await permissions.invokeMethod<bool>('ensureLocationPermission'),
        isTrue);
    await NextBillion.initNextBillionWithTileServer(key, tomtom);

    late NextbillionMapController map;
    var loads = 0;
    final results = <String>[];
    binding.reportData = {'requiresCompletion': true, 'completed': false};
    Future<void> waitForStyle(int expected, String action) async {
      final until = DateTime.now().add(const Duration(seconds: 40));
      while (loads < expected && DateTime.now().isBefore(until)) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pump(const Duration(milliseconds: 250));
      expect(loads, expected, reason: action);
    }

    Future<void> verifyLayers(String action) async {
      // Reuse the same IDs on every style, as the navigation renderer does.
      expect(map.onFeatureTapped.length, 4, reason: action);
      expect(map.onFeatureDrag.length, 4, reason: action);
      await map.addGeoJsonSource(source, data);
      await map.addLineLayer(source, line, const LineLayerProperties());
      // Ignoring the location stack, the line must sit immediately below it.
      Future<String?> aboveLine() => map.findBelowLayerId(['nbmap-location-']);
      expect(await aboveLine(), 'nbmap-location-shadow-layer', reason: action);
      await map.addSymbolLayer(source, route, const SymbolLayerProperties(),
          belowLayerId: 'nbmap-wayname-layer');
      expect(await aboveLine(), route, reason: action);
      await map.removeLayer(route);
      expect(await aboveLine(), 'nbmap-location-shadow-layer');
      await map.addSymbolLayer(source, route, const SymbolLayerProperties());
      await map.addCircleLayer(source, 'circle', const CircleLayerProperties(),
          belowLayerId: line);
      expect(await aboveLine(), route);
      await map.setGeoJsonSource(source, data);
      results.add(action);
      debugPrint('NB_RELOAD_PASS $loads $action');
    }

    Future<void> reload(String label, Future<void> Function() change) async {
      final expected = loads + 1;
      await change();
      await waitForStyle(expected, label);
      await verifyLayers(label);
    }

    Widget page({String? url, NBMapStyleType? theme}) => MaterialApp(
          home: NBMap(
            styleString: url,
            styleType: theme,
            initialCameraPosition:
                const CameraPosition(target: LatLng(38.882, -77.17), zoom: 13),
            myLocationEnabled: true,
            onMapCreated: (controller) => map = controller,
            onStyleLoadedCallback: () => loads++,
          ),
        );
    await tester.pumpWidget(page());
    await waitForStyle(1, 'initial');
    await verifyLayers('initial');
    await RegionalOffline.configure();
    debugPrint('NB_RELOAD_OFFLINE_CONFIGURED');
    for (var i = 0; i < cycles; i++) {
      final server = i.isEven ? tiler : tomtom;
      await reload('global-$i-${server.name}', () async {
        expect(await NextBillion.switchWellKnownTileServer(server), isTrue);
      });
      expect(
          await RegionalOffline.supportStatus(),
          server == tomtom
              ? RegionalOfflineSupportStatus.supported
              : RegionalOfflineSupportStatus.unsupportedTileServer);
    }
    await reload('night', () => map.setStyleType(NBMapStyleType.night));
    await reload('bright', () => map.setStyleType(NBMapStyleType.bright));
    await reload('controller', () async {
      expect(await map.switchTileServer(tiler), isTrue);
    });
    await reload('reinitialize',
        () => NextBillion.initNextBillionWithTileServer(key, tomtom));
    await reload('controller-night', () async {
      expect(await map.switchTileServer(tiler, styleType: NBMapStyleType.night),
          isTrue);
    });
    await reload('widget-bright',
        () => tester.pumpWidget(page(theme: NBMapStyleType.bright)));

    // Hold the next style response open to exercise the transition deterministically.
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final pending = server.first;
    try {
      final url = 'http://127.0.0.1:${server.port}/style.json';
      await tester.pumpWidget(page(url: url, theme: NBMapStyleType.night));
      final request = await pending.timeout(const Duration(seconds: 10));
      final unavailable = throwsA(isA<PlatformException>()
          .having((error) => error.code, 'code', 'STYLE_NOT_READY'));
      await expectLater(map.setGeoJsonSource(source, data), unavailable);
      await expectLater(map.removeLayer(route), unavailable);
      await reload('delayed-custom', () async {
        request.response.write('{"version":8,"sources":{},"layers":[]}');
        await request.response.close();
      });
      final count = loads;
      expect(await NextBillion.switchWellKnownTileServer(tomtom), isTrue);
      await tester.pump(const Duration(milliseconds: 500));
      expect(loads, count);
      await map.setGeoJsonSource(source, data);
    } finally {
      await server.close(force: true);
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 400));
    expect(map.disposed, isTrue);
    expect(await NextBillion.switchWellKnownTileServer(tiler), isTrue);
    await tester.pump(const Duration(milliseconds: 400));
    expect(loads, results.length);

    // One global change should reload both new maps exactly once.
    final counts = [0, 0];
    final controllers = <int, NextbillionMapController>{};
    await tester.pumpWidget(MaterialApp(
        home: Column(children: [
      for (var i = 0; i < 2; ++i)
        Expanded(
            child: NBMap(
          initialCameraPosition:
              const CameraPosition(target: LatLng(38.882, -77.17), zoom: 13),
          myLocationEnabled: i == 0,
          onMapCreated: (controller) => controllers[i] = controller,
          onStyleLoadedCallback: () => counts[i]++,
        )),
    ])));
    Future<void> checkBoth(int expected) async {
      final deadline = DateTime.now().add(const Duration(seconds: 40));
      while (counts.any((count) => count < expected) &&
          DateTime.now().isBefore(deadline)) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pump(const Duration(milliseconds: 300));
      expect(counts, [expected, expected]);
      expect(controllers, hasLength(2));
      for (var i = 0; i < 2; ++i) {
        final controller = controllers[i]!;
        await controller.addGeoJsonSource(source, data);
        await controller.addLineLayer(
            source, line, const LineLayerProperties());
        expect(await controller.findBelowLayerId(['nbmap-location-']),
            i == 0 ? 'nbmap-location-shadow-layer' : line);
      }
    }

    await checkBoth(1);
    expect(await NextBillion.switchWellKnownTileServer(tomtom), isTrue);
    await checkBoth(2);
    expect(loads, results.length);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 400));
    expect(controllers.values.every((c) => c.disposed), isTrue);
    debugPrint('NB_RELOAD_MULTI_PASS $counts');
    binding.reportData = {
      'completed': true,
      'checks': results,
      'multiMap': counts
    };
    debugPrint('NB_RELOAD_COMPLETE $loads');
  }, skip: !Platform.isAndroid, timeout: const Timeout(Duration(minutes: 4)));
}

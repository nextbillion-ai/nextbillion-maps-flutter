import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nb_maps_flutter/nb_maps_flutter.dart';
import 'package:nb_maps_flutter_example/main.dart' show MapsDemo;

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized()
    ..framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('Android keeps Regional Offline available across Orbis switches',
      (tester) async {
    final results = <Map<String, Object?>>[];
    binding.reportData = {
      'platform': Platform.operatingSystem,
      'requiresCompletion': true,
      'completed': false,
      'results': results,
    };

    const tomtom = WellKnownTileServer.nbTomtom;
    const orbis = WellKnownTileServer.nbTomtomOrbis;
    Future<void> checkOrbis(String id) async {
      expect(await RegionalOffline.supportStatus(),
          RegionalOfflineSupportStatus.supported);
      final styles = await NextBillion.predefinedStyles();
      expect(styles, isNotEmpty);
      expect(styles!.any((style) => style.url.startsWith('orbis://')), isTrue);
      final installed = await RegionalOffline.listInstalledRegions();
      expect(installed.every((region) => region.dataSourceId == 0), isTrue);
      results.add({'id': id, 'status': 'pass'});
      // ignore: avoid_print
      print('NB_DEVICE_CASE ${jsonEncode(results.last)}');
    }

    await NextBillion.initNextBillionWithTileServer(MapsDemo.accessKey, tomtom);
    final configuring = RegionalOffline.configure();
    expect(await NextBillion.switchWellKnownTileServer(orbis), isTrue);
    await configuring;
    await checkOrbis('ORBIS-PENDING-CONFIGURATION');

    expect(await NextBillion.switchWellKnownTileServer(tomtom), isTrue);
    expect(await NextBillion.switchWellKnownTileServer(orbis), isTrue);
    await checkOrbis('INIT-004');
    expect(await NextBillion.switchWellKnownTileServer(tomtom), isTrue);
    await NextBillion.initNextBillionWithTileServer(MapsDemo.accessKey, orbis);
    await checkOrbis('INIT-005');

    expect(await NextBillion.switchWellKnownTileServer(tomtom), isTrue);
    NextbillionMapController? map;
    var styleLoaded = false;
    try {
      await tester.pumpWidget(MaterialApp(
          home: NBMap(
              initialCameraPosition:
                  const CameraPosition(target: LatLng(0, 0), zoom: 0),
              styleString: '{"version":8,"sources":{},"layers":'
                  '[{"id":"background","type":"background","paint":'
                  '{"background-color":"#556677"}}]}',
              onMapCreated: (controller) => map = controller,
              onStyleLoadedCallback: () => styleLoaded = true)));
      final deadline = DateTime.now().add(const Duration(seconds: 30));
      while (
          (map == null || !styleLoaded) && DateTime.now().isBefore(deadline)) {
        await tester.pump(const Duration(milliseconds: 100));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      expect(map, isNotNull);
      expect(styleLoaded, isTrue);
      expect(await map!.switchTileServer(orbis), isTrue);
      await Future<void>.delayed(const Duration(seconds: 1));
      await checkOrbis('ORBIS-CONTROLLER-SWITCH');

      final page = await RegionalOffline.beginDownloadPage();
      expect(await RegionalOffline.shutdown(), isTrue);
      await RegionalOffline.endDownloadPage(page);
      await expectLater(
          RegionalOffline.listInstalledRegions(),
          throwsA(isA<PlatformException>()
              .having((error) => error.code, 'code', 'NOT_INITIALIZED')));
      expect(await RegionalOffline.shutdown(), isTrue);
      await RegionalOffline.configure(
          mapsBaseUrl: 'https://example.invalid/maps');
      expect(await RegionalOffline.shutdown(), isTrue);
      await RegionalOffline.configure();
      await checkOrbis('ORBIS-RECONFIGURE');
      binding.reportData!['completed'] = true;
    } finally {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    }
  }, skip: !Platform.isAndroid, timeout: const Timeout(Duration(minutes: 3)));
}

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nb_maps_flutter/nb_maps_flutter.dart';

/// Run in a fresh process. Only the loopback server provides catalog data.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Orbis snapshots read the cached catalog after a CDN failure',
      (tester) async {
    binding.reportData = {'requiresCompletion': true, 'completed': false};
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    var requests = 0;
    server.listen((request) async {
      final response = request.response;
      response.headers.set(HttpHeaders.cacheControlHeader, 'no-store');
      // Orbis has local ID 0 but published catalog paths use 1.
      if (request.uri.path != '/maps/1/basic/regions.gz') {
        response.statusCode = HttpStatus.notFound;
      } else if (++requests == 1) {
        response.add(gzip.encode(utf8.encode(
            '{"total":1,"results":[{"region_id":42,"country":"United States",'
            '"admin_l0":"United States","name":"Test region"}]}')));
      } else {
        response.statusCode = HttpStatus.serviceUnavailable;
      }
      await response.close();
    });

    await NextBillion.initNextBillionWithTileServer(
        'loopback-test', WellKnownTileServer.nbTomtomOrbis);
    expect(await RegionalOffline.supportStatus(),
        RegionalOfflineSupportStatus.supported);
    await RegionalOffline.configure(
        mapsBaseUrl: 'http://127.0.0.1:${server.port}/maps');
    final online = await RegionalOffline.fetchRegionList();
    expect(online.single.regionId, 42);
    final cached = await RegionalOffline.queryRegions();
    expect(requests, greaterThanOrEqualTo(2));
    expect(cached.catalog.single.regionId, 42);
    expect(cached.catalog.single.name, 'Test region');
    expect(cached.readinessIsBundleOnly, Platform.isIOS);
    if (Platform.isIOS) {
      await expectLater(
          RegionalOffline.shutdown(),
          throwsA(isA<PlatformException>()
              .having((error) => error.code, 'code', 'UNSUPPORTED_PLATFORM')));
    } else {
      expect(await RegionalOffline.shutdown(), isTrue);
    }
    binding.reportData!['completed'] = true;
  });
}

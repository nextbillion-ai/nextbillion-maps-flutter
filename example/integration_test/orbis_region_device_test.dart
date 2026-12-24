import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nb_maps_flutter/nb_maps_flutter.dart';

import 'support/network_probe.dart';

/// Use --keep-app-running and the same installation for both launches.
/// First run ORBIS_MODE=download on Wi-Fi, without creating a map. Then
/// disconnect the device and cold-start ORBIS_MODE=offline via USB.
/// ORBIS_MODE=online is a separate rendering check. Review the UI captures.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized()
    ..framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  const mode = String.fromEnvironment('ORBIS_MODE', defaultValue: 'download');
  const accessKey = String.fromEnvironment('ACCESS_KEY');
  const country = 'Malta';
  testWidgets('Orbis regional maps / $mode', (tester) async {
    final images = <String, String>{};
    final report = <String, dynamic>{
      'platform': Platform.operatingSystem,
      'mode': mode,
      'requiresCompletion': true,
      'completed': false,
      'snapshots': images,
    };
    binding.reportData = report;
    expect(accessKey, isNotEmpty);
    expect(['download', 'offline', 'online'], contains(mode));
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: Center(child: Text('Orbis · Malta')))));
    Future<void> verifyDisconnected() async {
      for (var i = 0; i < 3; i++) {
        final online = await canReachHttpServer(Uri.https(
            'nb-oregon-cdn.nextbillion.io',
            '/navigation/orbis/latest.json',
            {'probe': DateTime.now().microsecondsSinceEpoch.toString()}));
        expect(online, isFalse, reason: 'Device still reaches the CDN');
      }
      report['failedProbes'] = (report['failedProbes'] as int? ?? 0) + 3;
    }

    if (mode == 'offline') await verifyDisconnected();
    if (mode == 'online') {
      report['cdnReachable'] = await canReachHttpServer(Uri.https(
          'nb-oregon-cdn.nextbillion.io', '/navigation/orbis/latest.json'));
    }
    await NextBillion.initNextBillionWithTileServer(
        accessKey, WellKnownTileServer.nbTomtomOrbis);
    expect(await RegionalOffline.supportStatus(),
        RegionalOfflineSupportStatus.supported);
    await RegionalOffline.configure();
    final page = await RegionalOffline.beginDownloadPage();
    addTearDown(() => RegionalOffline.endDownloadPage(page));
    final regions = await RegionalOffline.fetchRegionList(country: country);
    final row = regions.singleWhere((item) => item.name == country);
    final id = row.regionId;
    report.addAll(
        {'regionId': id, 'bytes': row.totalSize, 'tiles': row.tileCount});
    debugPrint('ORBIS catalog id=$id bytes=${row.totalSize}');
    Future<RegionalOfflineInstalledRegion?> readRegion() async {
      final installed = await RegionalOffline.listInstalledRegions();
      for (final entry in installed) {
        if (entry.regionId == id && entry.allTarsOk) return entry;
      }
      return null;
    }

    final phases = <String>[];
    report['phases'] = phases;
    final progress = RegionalOffline.downloadProgress.listen((rows) {
      for (final task in rows.where((t) => t.regionId == id)) {
        if (phases.isEmpty || phases.last != task.nativeState) {
          phases.add(task.nativeState);
          debugPrint(
              'ORBIS state=${task.nativeState} bytes=${task.downloadedBytes}');
        }
      }
    });
    addTearDown(progress.cancel);
    final previous = await readRegion();
    report['alreadyInstalled'] = previous != null;
    if (mode == 'download') {
      final detail = (await RegionalOffline.fetchRegionDetail(id)).detail!;
      expect(detail.regionId, id);
      expect(detail.packages, isNotEmpty);
      report['expectedPackages'] = detail.packages.length;
      if (previous == null) {
        final tasks = await RegionalOffline.getDownloadProgress();
        final existing = tasks.where((t) => t.regionId == id).firstOrNull;
        if (existing?.state == RegionalOfflineDownloadState.pausedNetwork) {
          await RegionalOffline.controlDownload(
              id, RegionalOfflineDownloadAction.resume);
          debugPrint('ORBIS resumed');
        } else if (existing == null ||
            existing.state == RegionalOfflineDownloadState.failed ||
            existing.state == RegionalOfflineDownloadState.cancelled) {
          await RegionalOffline.downloadRegion(id);
          debugPrint('ORBIS submitted');
        }
      }
    } else {
      expect(previous, isNotNull, reason: 'Run download first');
    }

    final deadline = DateTime.now().add(const Duration(minutes: 6));
    var iteration = 0;
    var retries = 0;
    while (true) {
      final region = await readRegion();
      final preview = await RegionalOffline.getPreviewBundleImportStatus();
      if (region != null && preview.previewBundleReady) {
        expect(region.dataSourceId, 0);
        expect(region.packageCount, greaterThan(0));
        final local = (await RegionalOffline.loadOfflineDetail(id)).detail!;
        expect(local.regionId, id);
        expect(region.packageCount, local.packages.length);
        report.addAll({
          'source': region.dataSourceId,
          'packages': region.packageCount,
          'allTarsOk': region.allTarsOk,
          'previewReady': preview.previewBundleReady,
          'installedBytes': region.totalBytes,
        });
        debugPrint(
            'ORBIS installed packages=${region.packageCount} preview=true');
        break;
      }
      final tasks = await RegionalOffline.getDownloadProgress();
      for (final t in tasks.where((t) => t.regionId == id)) {
        if (mode == 'download' &&
            t.state == RegionalOfflineDownloadState.pausedNetwork &&
            retries < 3 &&
            iteration % 10 == 0 &&
            await canReachHttpServer(Uri.https('nb-oregon-cdn.nextbillion.io',
                '/navigation/orbis/latest.json'))) {
          await RegionalOffline.controlDownload(
              id, RegionalOfflineDownloadAction.resume);
          report['networkRetries'] = ++retries;
        }
        if (t.state == RegionalOfflineDownloadState.failed ||
            t.state == RegionalOfflineDownloadState.failedStorage) {
          fail('Download failed: ${t.errorMessage}');
        }
      }
      if (iteration++ % 10 == 0) {
        debugPrint('ORBIS waiting installed=${region != null} '
            'ready=${preview.previewBundleReady} error=${preview.lastErrorCode} '
            'progress=${tasks.map((e) => e.percent).toList()}');
      }
      if (DateTime.now().isAfter(deadline)) {
        fail('Preview or install timeout: ${preview.lastErrorMessage}');
      }
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    if (mode != 'download') {
      NextbillionMapController? map;
      var loads = 0;
      var idle = 0;
      const valletta = LatLng(35.8989, 14.5146);
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: NBMap(
        annotationOrder: const [],
        initialCameraPosition: const CameraPosition(target: valletta, zoom: 15),
        onMapCreated: (value) => map = value,
        onStyleLoadedCallback: () => loads++,
        onMapIdle: () => idle++,
      ))));
      Future<void> waitFor(bool Function() ready) async {
        final until = DateTime.now().add(const Duration(seconds: 55));
        while (!ready() && DateTime.now().isBefore(until)) {
          await tester.pump(const Duration(milliseconds: 200));
          await Future<void>.delayed(const Duration(milliseconds: 200));
        }
        expect(ready(), isTrue, reason: 'Map loads=$loads idle=$idle');
      }

      await waitFor(() => map != null && loads > 0);
      Future<void> capture(String name, int previousIdle) async {
        await waitFor(() => idle > previousIdle);
        await Future<void>.delayed(const Duration(seconds: 1));
        debugPrint('ORBIS capture $name');
        if (Platform.isIOS) {
          final bytes =
              await const MethodChannel('plugins.flutter.io/integration_test')
                  .invokeMethod<List<dynamic>>(
                      'captureScreenshot', {'name': name});
          expect(bytes, isNotEmpty);
          final png = Uint8List.fromList(bytes!.cast<int>());
          images[name] = base64Encode(png);
          // Exclude the logo and debug banner. A successful style callback
          // alone can still leave a solid background while tiles load.
          final codec = await ui.instantiateImageCodec(png);
          final frame = await codec.getNextFrame();
          final image = frame.image;
          try {
            final pixels = await image.toByteData();
            final colors = <int>{};
            for (var y = image.height ~/ 4; y < image.height * 3 ~/ 4; y += 8) {
              for (var x = image.width ~/ 4; x < image.width * 3 ~/ 4; x += 8) {
                colors.add(pixels!.getUint32(4 * (y * image.width + x)));
              }
            }
            report['${name}Colors'] = colors.length;
            expect(colors.length, greaterThan(16), reason: 'Blank map: $name');
          } finally {
            image.dispose();
            codec.dispose();
          }
        } else {
          // Capture the Android SurfaceView from the host with adb screencap.
          await Future<void>.delayed(const Duration(seconds: 4));
        }
      }

      await capture('valletta-bright', 0);
      final focused = await map!.focusPreviewRegion(id);
      report['focus'] = focused;
      debugPrint('ORBIS focus=$focused');
      await Future<void>.delayed(const Duration(seconds: 2));
      await map!.moveCamera(
          CameraUpdate.newLatLngZoom(const LatLng(35.9125, 14.5042), 15));
      final before = loads;
      final previousIdle = idle;
      await map!.setStyleType(NBMapStyleType.night);
      await waitFor(() => loads > before);
      await capture('sliema-night', previousIdle);
      report.addAll({'styleLoads': loads, 'idleEvents': idle});
      if (mode == 'offline') await verifyDisconnected();
      expect(focused, isTrue);
      expect(idle, greaterThanOrEqualTo(2));
    }
    report['completed'] = true;
  }, timeout: const Timeout(Duration(minutes: 10)));
}

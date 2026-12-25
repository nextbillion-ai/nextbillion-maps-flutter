# Flutter Maps integration

This branch uses iOS Maps 2.5.0 through Swift Package Manager (SPM) and
Android Maps 3.5.0. From Flutter plugin **4.0.0-beta.1 onward, iOS supports only SPM**;
CocoaPods support and both Podspec files have been removed. Flutter 3.41+ is
required because the package depends on the generated FlutterFramework SPM package
(full builds are validated with Flutter 3.44). The Flutter iOS host must target
iOS 13 or later, which is also the Swift package's minimum. Android requires
compileSdk 34 or later and minSdk 23; the plugin includes a Kotlin adapter for
the native regional-offline coroutine APIs.

## iOS dependency installation

Use a Flutter SDK with SPM support (validated with Flutter 3.44.0) and enable it
in the host application's `pubspec.yaml`:

```yaml
flutter:
  config:
    enable-swift-package-manager: true
```

```sh
flutter pub get
flutter build ios --simulator --debug
```

Flutter registers the plugin's Swift package and the official
`maps-ios-distribution` package, pinned to **2.5.0**. Run `flutter pub get`
after changing dependencies so Flutter regenerates its plugin package metadata
before building.

For existing apps, remove any explicit `NextBillionMap` Pod override and migrate
the map plugin to SPM. Other dependencies can continue using CocoaPods if needed.
The example uses SPM for all its iOS plugins and has no Podfile, Pods build phases,
Pods workspace references or Pods xcconfig includes. See the
[changelog](../CHANGELOG.md) for the SDK upgrade notes.

## Android installation

The plugin resolves `ai.nextbillion:nb-maps-android:3.5.0` from Maven Central.
Declare `mavenCentral()` in the Android host's repositories as shown in the
[example's Gradle configuration](../example/android/build.gradle). Hosts that
centralize repositories can add it under
`dependencyResolutionManagement.repositories` in `settings.gradle`.

```sh
cd example
flutter build apk --release --target-platform android-arm64
```

## Tile servers

```dart
await NextBillion.initNextBillionWithTileServer(
  accessKey,
  WellKnownTileServer.nbTomtomOrbis,
);
```

TomTom, MapTiler and TomTom Orbis support online maps. Predefined style URIs
(`tomtom://`, `maptiler://`, `orbis://`) can be passed to `styleString`. Use
`NextBillion.predefinedStyles()` to obtain URLs for the active server.

On Android, a global tile server change reloads registered maps using predefined
styles. The switch result indicates acceptance. Wait for each map's
`onStyleLoadedCallback` before recreating its sources and overlays. Style
operations during a reload can return `STYLE_NOT_READY`. Inline styles and
custom URLs are not automatically replaced. For cross-platform apps, select
the tile server before creating the maps.

On iOS, `styleString` accepts style URLs and local file/asset paths, but not
inline JSON. Unsupported JSON is rejected with `UNSUPPORTED_STYLE_JSON`; write
it to a local file and pass its `file://` URL instead. Android also accepts inline
JSON styles.

Regional Offline supports **TomTom** and **TomTom Orbis**. MapTiler returns
`RegionalOfflineSupportStatus.unsupportedTileServer`. The old
`tomtomRequired` constant remains an alias. TomTom (local data source 1) and
Orbis (0) keep separate catalogs, packages and Preview resources. Use the
active provider's installed records. Orbis supports bright and night offline.
Satellite needs a network connection.

Android supports switching to Orbis after configuration. Reload the catalog
and installed records after switching. If a list or download request fails with
`CANCELLED` during the switch, select the region again from the new catalog.

## Regional package API

Regional Offline uses IDs from the CDN catalog. Existing legacy pack IDs cannot
be used with these APIs.

### Default storage and independent map loading

Database locations are owned by the native SDK. The plugin does not set or expose
a destination database path; applications do not need to create directories or
configure a cache root. `mapsBaseUrl` selects a custom maps CDN.

Build `NBMap` immediately. Regional Offline configuration, catalog requests and
Preview preparation are separate asynchronous work: do not wrap the map in a
FutureBuilder waiting for them, wait for `previewBundleReady` before showing the
map, or await offline preloading before `runApp`. Only the normal NextBillion
account initialization is required before creating a map.

The example mounts its map in the first Flutter frame, then starts offline setup. Android
configuration runs on IO; iOS configuration and local storage queries use a
background serial queue. Same-CDN iOS configuration requests share the in-flight
initialization, while a conflicting CDN is rejected. Flutter replies, listeners
and UI/lifecycle operations stay on the main thread. Preview status reads use the
SDK's published snapshot. Map creation and style loading do not wait for offline
configuration, metadata reads, imports or Preview readiness. Offline failures are
shown separately and do not remove the map.

Native SDK downloads/imports can still consume CPU, disk and network bandwidth.
Verify frame timing and map resource loading on devices during initialization
and downloads; background dispatch and widget tests alone do not establish
absence of resource contention inside the SDK.

### Country catalogs

With `RegionalOffline.configure()`, both SDKs refresh the active provider's
release metadata before catalog requests. TomTom uses `navigation/latest.json`
and Orbis uses `navigation/orbis/latest.json`. The SDK handles the release
format, CDN paths and local provider IDs. A previously fetched catalog can
be served from cache when offline. A first request may still need the network.

Automatic mode defaults to the United States catalog. Pass a full English
country name for another catalog and use its returned region IDs for detail
and download requests. The SDK associates each listed region with its source.
The catalog can assign a different ID to the same geographic region in a new
release. Use `listInstalledRegions()` to manage existing local installations.

An explicit `mapsBaseUrl` selects a single custom maps directory. The native
SDKs also support named catalog sources and an explicit ambient directory and
version. The Flutter configuration currently exposes the maps directory.

```dart
await NextBillion.initNextBillionWithTileServer(
  accessKey,
  WellKnownTileServer.nbTomtom,
);
await RegionalOffline.configure();
// Optional: configure(mapsBaseUrl: 'https://your-cdn.example/maps').

final regions = await RegionalOffline.fetchRegionList(country: 'Australia');
final installed = await RegionalOffline.listInstalledRegions();
final detail = await RegionalOffline.fetchRegionDetail(regions.first.regionId);

await RegionalOffline.downloadRegion(regions.first.regionId);
// Success here means accepted/enqueued, not fully downloaded.
```

Byte counts and source timestamps are integers. The plugin returns timestamps
in the units supplied by the SDK.

`queryRegions()` combines `fetchRegionList()`, `listInstalledRegions()` and
`offlinePreviewResourceStatus()`. Keep the provider fixed during the query.
`loadOfflineDetail(regionId)` only reads local detail and can return null fields.
`hasInstalledRegions()` and `offlinePreviewResourceStatus()` are available for
local checks. `controller.focusPreviewRegion(regionId)` focuses a particular map
on installed tile coverage, returning false when usable coverage is unavailable.

### Orbis download and offline display regression

Select `WellKnownTileServer.nbTomtomOrbis` before creating a map. Pass
`country: 'Malta'` to `RegionalOffline.fetchRegionList` to retrieve the sample
region. A countryless request targets the US catalog, which may be absent
from the active provider's release.

Run the following from `example/` on a USB-connected test device with a fresh
installation. The download phase does not create a map.

```sh
NB_TEST_OUTPUT=test_results/orbis-download flutter drive -d "$DEVICE" --keep-app-running \
  --driver=test_driver/offline_device.dart \
  --target=integration_test/orbis_region_device_test.dart \
  --dart-define=ACCESS_KEY="$NB_TEST_API_KEY" --dart-define=ORBIS_MODE=download
```

Stop the test process, preserve application data and disconnect Wi-Fi and
cellular data. Repeat with `ORBIS_MODE=offline` and a different `NB_TEST_OUTPUT`
directory. Check the Valletta bright and Sliema night screenshots for streets,
buildings and labels. iOS saves UI captures with the report. On Android,
capture the platform view with `adb exec-out screencap -p` at each
`ORBIS capture` log entry. `ORBIS_MODE=online` records CDN reachability but
does not require disconnection and cannot establish offline rendering.

### Changing a custom CDN

An explicit `mapsBaseUrl` remains fixed across provider changes. Android can
release its manager and configure a different CDN in the same process.

```dart
if (await RegionalOffline.shutdown()) {
  await RegionalOffline.configure(mapsBaseUrl: newMapsBaseUrl);
}
```

Shutdown returns false when a download is pending, active or queued. Pause or
cancel active tasks before retrying. A successful shutdown ends the download
page and preserves installed packages. Open a new page after configuration.
On iOS, `shutdown()` returns a platform error with code `UNSUPPORTED_PLATFORM`.
Changing a custom CDN on iOS requires an app restart.

### Page sessions and events

Configure before subscribing. Each subscription receives a current snapshot and
then live updates. Concurrent progress and Preview subscriptions share a native
event channel; cancelling one does not stop the others or cancel SDK downloads.

```dart
final pageId = await RegionalOffline.beginDownloadPage();
final progressSubscription = RegionalOffline.downloadProgress.listen((tasks) {
  for (final task in tasks) {
    // Update UI with regionId, state, bytes, percent and optional error details.
  }
});
final previewSubscription = RegionalOffline.previewBundleImportStatus.listen(
  (status) { /* Show preparing / waitingForNetwork / previewBundleReady. */ },
);

// In the Flutter route's cleanup, also when the Activity remains alive:
await progressSubscription.cancel();
await previewSubscription.cancel();
await RegionalOffline.endDownloadPage(pageId);
```

A token from an older page cannot close the current page session. Android
adapts the host lifecycle to a page-specific LifecycleOwner; iOS scopes its
download-page session to the Flutter route token.

Use `controlDownload(regionId, RegionalOfflineDownloadAction.pause)` to pause;
`resume`, `cancel`, and `delete` are also supported. Control method completion
acknowledges the action; deletion/installation can continue asynchronously.

Do not infer completion from `percent == 100` alone. On iOS, package installation
may be followed by `preparingOfflineDisplay` until Preview activation succeeds.
Android normally waits for Preview before transfer; completed tasks and normal
cancellations can disappear from the task map. Refresh installed records when
restoring a page, and handle the independent Preview status. iOS resource probes
currently derive their flags from Bundle readiness, indicated by
`readinessIsBundleOnly`.

Operation failures use `PlatformException` with stable codes such as
`NOT_INITIALIZED`, `UNSUPPORTED_TILE_SERVER`, `NETWORK`, or native-specific storage
and package errors. Native details are preserved. Android task progress may only
provide diagnostic `errorMessage`, without a structured error code.

SDK downloads are process-wide. Leaving a page releases its session/listeners
but does not delete installed data. Persistent Android background downloading
requires a host foreground service and the SDK's `DownloadForegroundHook`; the
plugin does not install such a service or request notification permission.

The example app includes **Regional Offline** with country filtering, preview
status, catalog downloads, task controls, installed rows, and map focusing.

## Route trimming

Create a GeoJSON source with `GeojsonSourceProperties(lineMetrics: true)`, then
use a line gradient and trim interval:

```dart
await controller.addLineLayer('route-source', 'route-layer',
  const LineLayerProperties(
    lineWidth: 6,
    lineGradient: ['interpolate', ['linear'], ['line-progress'], 0, '#0088ff', 1, '#0088ff'],
    lineTrimOffset: [0.0, 0.0],
    lineTrimColor: '#888888',
  ),
);

await controller.setLineLayerProperties('route-layer',
  const LineLayerProperties(lineTrimOffset: [0.0, 0.45]),
);
```

The interval is normalized to `[0, 1]`, with start <= end. A raw numeric interval
is converted to a literal expression; explicit `['literal', [start, end]]` and
supported style expressions can also be used. The trimmed portion uses trimColor
or becomes transparent. Updates preserve the existing source and layer.

## Legacy compatibility and authentication

Android Maps 3.5.0 keeps Google Play Services Location optional. The
SDK includes consumer R8 rules for its optional task callback types, and
hosts without Google location continue to use the SDK's Android location fallback.

The new Android and iOS SDKs removed the legacy offline-pack APIs.
`downloadOfflineRegion`, `getListOfRegions`, `updateOfflineRegionMetadata`,
`deleteOfflineRegion`, `setOfflineTileCountLimit`, `mergeOfflineRegions` and
`installOfflineMapTiles` return `LEGACY_OFFLINE_UNSUPPORTED`. Use
`RegionalOffline` to manage downloaded catalog regions.

Clear the dynamic API key header using
`await NextBillion.setApiKeyHeaderName(null)` to restore query authentication.
This setting is independent of general custom HTTP headers.

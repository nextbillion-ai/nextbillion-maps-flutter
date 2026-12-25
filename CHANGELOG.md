## v4.1.0

- **Breaking change.** Remove `getTelemetryEnabled()` and `setTelemetryEnabled()` from `NextbillionMapController` and the platform interface. If your app calls either method, remove those calls before upgrading.
- Upgrade Android Maps to 3.5.0 from Maven Central and iOS Maps to 2.5.0 via Swift Package Manager.
- Add Regional Offline downloads and offline rendering for TomTom Orbis on Android and iOS. The example app uses Malta for Orbis downloads and route playback. MapTiler remains online-only.
- Allow Android apps to switch to Orbis during or after Regional Offline configuration.
- Use the cached catalog in `RegionalOffline.queryRegions()` when the network request fails and a cached copy is available. Keep the tile server unchanged until the query completes.
- Add `RegionalOffline.shutdown()` on Android so apps can change the CDN without restarting. On iOS, calling this method returns `UNSUPPORTED_PLATFORM`.
- Use `RegionalOfflineSupportStatus.unsupportedTileServer` for unsupported providers. The previous `tomtomRequired` name remains available as a deprecated alias.
- On iOS, position the attribution button with the logo and show it when `onAttributionClick` is set. Use `logoViewMargins` to move both together.

## v4.0.3

- Fix an Android crash that could occur when removing a map while Flutter was resizing it. Maps that use a `SurfaceView` now fall back to hybrid composition by default.
- Set `useHybridCompositionOverride` to `false` for one map or `NBMap.useHybridComposition` to `false` globally to restore the legacy VirtualDisplay fallback. This opts out of the crash fix.

## v4.0.2

- Upgrade Android Maps to 3.4.2 to fix a native crash when a duplicate GeoJSON source is rejected while an update is pending.
- Return `MAP_ERROR` on Android and iOS when `addGeoJsonSource` or `addSource` receives an ID already in use. The original source remains available for updates.
- On iOS, return `STYLE_NOT_READY` when adding a source before the style is available and report invalid GeoJSON passed to `addGeoJsonSource` as `MAP_ERROR`.

## v4.0.1

- Upgrade the Android Maps SDK to 3.4.1.
- Fix an Android crash when a style reload or tile server switch removes a layer referenced by the location indicator. The indicator now stays above dynamic overlays without retaining their layer IDs.
- Notify each affected Android map once per loaded style after a global tile server change. Wait for that map's `onStyleLoadedCallback` before restoring custom layers.
- Return `STYLE_NOT_READY` on Android when a style operation targets a map that is still loading its new style.
- Apply `NBMap.styleType` on Android when no custom style is supplied. A nonempty `styleString` takes precedence.

## v4.0.0

- Upgrade Android Maps to 3.4.0 from Maven Central.
- Upgrade iOS Maps to 2.4.0 through `maps-ios-distribution`.
- Add catalog-based Regional Offline downloads, installed-region management, and offline map rendering on Android and iOS.
- **Breaking:** Legacy offline-pack downloads and database imports return `LEGACY_OFFLINE_UNSUPPORTED`. Use `RegionalOffline` to download regions from the catalog.
- **Breaking:** Remove `NextbillionMapController.setStyleString()`. Use `setStyleType()` for predefined styles and `NBMap.styleString` for custom styles.
- **Breaking (iOS):** Require Swift Package Manager and iOS 13 or later. Flutter 3.41 or later is required.

## v4.0.0-beta.2

- Upgrade iOS Maps to 2.4.0-beta.4 and Android Maps to 3.4.0-SNAPSHOT.
- Resolve the Android Snapshot from the NextBillion Artifact Registry.
- Retain the Orbis switch guard after Regional Offline setup because Android 3.4.0-SNAPSHOT still has an asynchronous tile-sync crash. Use the SDK's optional Google Location R8 rules.
- Use the native automatic offline release discovery path and look up regions in their country catalog before requesting details or downloads.

## v4.0.0-beta.1, Nov 04, 2026

First beta of the upcoming 4.0.0 release, including the breaking API and iOS SPM changes below.

- **Breaking:** Remove `NextbillionMapController.setStyleString()` and its platform-interface and native-channel APIs. Use `setStyleType()` for predefined styles and `NBMap.styleString` for custom style configuration.
- Bundle the plugin's own iOS privacy manifest through SPM for its UserDefaults preference access.
- Reject unsupported inline JSON `NBMap.styleString` configuration on iOS with UNSUPPORTED_STYLE_JSON; document local-file and style-URL alternatives.
- Add an iOS Simulator SPM build and bundled privacy-manifest check to CI; resolve native binary dependencies before Flutter to avoid cold-cache SwiftPM download races.
- Restore iOS idle, camera-move-start, attribution and tracking-dismissed callbacks by accepting legacy empty-array event payloads and emitting null for payload-free events.
- Load file:// style URLs as local files on both platforms instead of resolving them as Flutter assets.
- Preserve non-ASCII feature properties in iOS rendered-feature queries with UTF-8 and correct nonzero-origin rectangle bounds.
- Fix Android virtual-display MapView retention by keeping getView stable through Flutter teardown; verify Java/Dart object release after 100 full page lifecycles.
- Ship narrow consumer R8 rules for the native SDK's optional Google task callbacks, so Release hosts without Play Services Location build successfully.
- Reject boolean/fractional regional IDs consistently and strengthen physical-offline probes and incomplete-test failure reporting.
- Select the native service before map creation and use setStyleType for styles within that service. Document existing-MapView cross-service switching as outside this release's scope; retain the compatibility bridge and show only style controls inside the example map page.
- Pin iOS Maps 2.3.3 through Swift Package Manager for the native offline-snapshot fix; upgrade Android Maps to 3.3.1 and compileSdk to 34.
- Add TomTom Orbis selection and support native style URIs on both platforms.
- Add typed Regional Offline catalog, detail, installed-region, download-control, progress and Preview APIs with scoped page lifecycle handling.
- Add lineTrimOffset, lineTrimColor and incremental line-layer property updates.
- Synchronize Flutter style callbacks after native reloads and fix legacy iOS offline result/event handling.
- Surface the Android 3.3.1 Orbis refresh limitation as SDK_UPDATE_REQUIRED before changing an initialized regional-offline runtime.
- Add a Regional Offline example and an integration guide.
- Add an offline map and local route playback test page and physical-device integration tests.
- Apply country filtering in Flutter when static CDN catalogs ignore the native request's country parameter; keep catalog results immutable.
- Fix disposal during initialization, native drag parsing, legacy download observer cleanup, snapshot cancellation and FileSource release, invalid coordinate inputs, and SDK-managed offline database import.
- Fix annotation-manager retention across style reloads, iOS controller creation with slow/failed styles, active legacy download deletion, and iOS cache-error encoding.
- Import offline-pack databases through native SDK APIs using isolated writable copies; preserve input files, complete after import, and discard late engine replies.
- Expand regression coverage for regional downloads, lifecycle handling, and snapshots.
- Keep SDK default database storage without an external destination setting; move offline initialization and local storage queries off the map thread, coalesce iOS setup, and guard Orbis switches while Android setup is pending.
- Start example offline setup after the first frame and add three map-loading regressions to CI for delayed/failed setup and pending Preview/catalog data.
- Enable project-level SPM in the plugin repository as well as the example so dependency setup works after Podspec removal.
- **Breaking:** Require Flutter 3.41+ for the generated FlutterFramework SPM dependency (full builds validated with Flutter 3.44); older Flutter releases fail dependency resolution early.
- **Breaking (iOS):** From 4.0.0-beta.1 onward, support only Swift Package Manager. Remove the plugin Podspec, native SDK fallback Podspec and example CocoaPods integration; host apps must enable SPM.

## v3.4.2, Oct 06, 2026
- Prevent crashes when annotation collections are read before the map style and annotation managers are initialized.
- Defer symbol, line, circle, and fill operations invoked before style loading until their managers are ready, while preserving the existing behavior for operations invoked after style loading.
- Safely handle disabled annotation managers and pending annotation operations when the map controller is disposed.

## v3.4.1, Jun 20, 2026
- Upgrade iOS Maps SDK to 2.1.7 to fix `NextBillion.setApiKeyHeaderName` not work on iOS

## v3.4.0, May 26, 2026
- Migrate iOS plugin integration to Swift Package Manager (SPM), including new `Package.swift` and iOS source layout updates.
- Raise the minimum supported iOS version to `12.0` for SPM-based integration.
- Update CI Flutter version to `3.44.0` to align with newer Dart/SDK requirements.
- Fix dependency resolution for CI and tests by aligning `mockito` and test imports with current Flutter SDK constraints.
- Remove `permission_handler` from example and replace location permission requests with native Android/iOS channel implementations.
- Clean up example iOS project to remove CocoaPods integration artifacts and keep SPM-only dependency wiring.
- Upgrade example Android toolchain to reduce upcoming Flutter compatibility warnings:
  - Gradle wrapper `8.14`
  - Android Gradle Plugin `8.11.1`
  - Kotlin plugin `2.2.20`
  - Java/Kotlin JVM target `17`
  - `device_info_plus` to `^13.1.0`

## v3.3.2, Apr 29, 2026
- Upgrade iOS Maps SDK to 2.1.5 and Android maps to 3.1.1 to support **line-trim-offset** expression
## v3.3.1, Apr 03, 2026
- Bump iOS Maps SDK to 2.1.3 to fix UA format issue
- 
## v3.3.0, Mar 25, 2026
- Bump iOS Maps SDK to 2.1.2 to support apikey security enhancement
- Bump iOS Maps SDK to 3.1.0 to support apikey security enhancement
- Starting from this version, you can configure security restrictions for Android and iOS apps at [https://console.nextbillion.ai/credentials](https://console.nextbillion.ai/credentials).
## v3.2.1, Mar 04, 2026
- Bump iOS Maps SDK to 2.0.3 to solve `ngl_interpolate:withCurveType:parameters:stops:` warning
- Bump to solve `NSPredicate: Use of NGL_MATCH as an NSExpression function is forbidden` warning

## v3.2.0, Feb 02, 2026
* Upgrade Android maps native version to 3.0.0

## v3.0.3, Sep 30, 2025
* Upgrade Android maps native version to 2.0.1 to support 16kb alignment
* Upgrade the minSdkVersion from 21 to 23 to support 16kb alignment configuration

## v3.0.2, Sep 19, 2025
* Fix `onUserLocationUpdated` not called on `v3.0.0` and `v3.0.1` versions

## v3.0.1, Sep 19, 2025
* Remove some print logs on iOS native SDK

## v3.0.0, Sep 18, 2025
### Major Features
* **Map Style Switching**: Add comprehensive support for dynamic map style switching
  - Add `WellKnownTileServer` enum for TomTom and MapTiler tile servers
  - Add `NBMapStyleType` enum for bright, night, and satellite styles
  - Add `NbDefaultStyle` class for style configuration with name, URL, and version
  - Implement `getPredefinedMapStyles()` method to fetch available styles from tile server
  - Implement `setMapStyleType()` method for programmatic style switching
  - Add style switching example page with both type-based and URL-based switching

* **iOS Metal Rendering**: Major performance upgrade for iOS platform
  - Migrate to Metal-based rendering engine (NextBillionMap 2.0.1)
  - Significant performance improvements over OpenGL-based rendering
  - Better GPU utilization and reduced battery consumption
  - Enhanced graphics quality and smoother animations
  - Support for advanced iOS graphics capabilities

### API Enhancements
* **NextBillion Configuration**: Add new configuration methods
  - Add `getBaseUri()` and `setBaseUri()` methods for custom tile server configuration
  - Add support for dynamic tile server switching
  - Improve API flexibility for custom deployment scenarios

### Bug Fixes
* **Camera Updates**: Fix critical camera operation issues
  - Fix typo in Android `Convert.java`: "zoozmBy" → "zoomBy" 
  - Fix `zoomBy` camera update with focus point support
  - Fix `scrollBy` method return value handling
  - Resolve `IllegalArgumentException` when using `zoomBy` with focus coordinates

### Testing & Quality
* **Test Coverage**: Improve test reliability and coverage
  - Fix Mockito test configuration for `updateMapOptions` method
  - Update mock method channel to use `invokeMapMethod` instead of `invokeMethod`
  - Add comprehensive test coverage for new map style features
  - Fix CI/CD pipeline issues and Flutter version compatibility

### Development & Tooling
* **Build System**: Update build configurations
  - Update Android Gradle Plugin to 8.9.2 for better compatibility
  - Update Gradle wrapper to support newer Java versions
  - Fix lint issues across Android and iOS native code
  - Update Flutter version requirements to 3.24.0+
  - Degrade Mockito version for better compatibility

### Example Application
* **Map Style Demo**: Add comprehensive style switching demonstration
  - New `MapStyleSwitchPage` with dual-mode switching (type vs URL)
  - Real-time style preview and switching capabilities
  - Style loading status indicators and error handling
  - Support for both predefined and custom style URLs

### Breaking Changes
* **Version Bump**: Major version increase to 3.0.0
  - Updated minimum Flutter version to 3.24.0
  - Updated Dart SDK requirement to >=3.5.0 <4.0.0
  - Some internal API changes for improved type safety

* **iOS Metal Migration**: Important iOS compatibility notes
  - iOS SDK upgraded to NextBillionMap 2.0.1 (Metal-based)
  - Requires iOS 12+ for Metal rendering support
  - May require testing on iOS devices to verify Metal compatibility
  - OpenGL-based rendering is no longer supported on iOS

### Platform Support
* **iOS Metal Migration**: Major iOS rendering engine upgrade
  - Migrate iOS SDK from NextBillionMap 1.1.5 to 2.0.0
  - Transition from OpenGL to Metal rendering engine for improved performance
  - Enhanced GPU utilization and reduced CPU overhead on iOS devices
  - Better graphics performance and smoother map rendering
  - Improved memory management and power efficiency
  - Support for advanced iOS graphics features and optimizations

* **Android SDK Update**: Update Android native SDK
  - Update Android SDK from 1.2.0 to 1.3.0-beta.2
  - Enhanced tile server configuration capabilities
  - Improved performance and stability

* **Cross-Platform**: Enhanced platform implementations
  - Improved iOS style switching implementation with Metal support
  - Enhanced Android tile server configuration
  - Better error handling across both platforms
  - Unified API experience despite different underlying rendering engines

## v2.3.0, Aug 28
* **Encoded Geometry Support**: Add support for Google polyline encoded geometry strings in LineOptions
  - Add `encodedGeometry` and `encodedGeometryPrecision` fields to LineOptions for efficient route rendering
  - Implement PolylineDecoder for both Android and iOS platforms to handle encoded geometry decoding
  - Support for Google's polyline encoding algorithm with configurable precision levels
  - Significant performance improvement for routes with large numbers of coordinates

## v2.2.0, Jun 26, 2025
* Update Android native SDK to 1.2.0 , There're some lint issue fix on this version

## v2.1.0, May 14, 2025
* Update Android maps dependency to 1.1.7 to fix error
  - Error logs :
  - drawable/nbmap_user_icon_shadow has unresolved theme attributes! Consider using Resources.getDrawable(int, Theme) or Context.getDrawable(int). W/Resources(27021): java.lang.RuntimeException

## v2.0.0, Apr 15, 2025
* Update project to support flutter 3.29, Fixed PluginRegistry.Registrar issue
* resolved lint issues, updated description of the library

## v1.2.0, Dec 16, 2024
* Adapting to Android Gradle Plugin 8.0 Without Using the AGP Upgrading Assistant

## v1.1.0, Nov 28, 2024
* Update Android NB Maps SDK to 1.1.5 
* Adapt to Android Gradle Plugin 8.0
* Upgrade the compile SDK version to 34 to support Flutter SDK 3.24.0+

## v1.0.0, Sept 5, 2024
* Pinned `NextBillionMap` dependency to version `1.1.5`.

## v0.4.3, Sep 4, 2024
* Update Android NB Maps SDK to 1.1.4 and Update iOS NB Maps framework to 1.1.5
  * Modify user agent for Android and iOS
  * Add cross-platform info into the native user agent

## v0.4.2, June 6, 2024
* Update Android NB Maps SDK to 1.1.3 and Update iOS NB Maps framework to 1.1.4

## v0.4.1, June 5, 2024
* Add setUserId method to NextBillion
* Add getUserId method to NextBillion
* Add getNbId method to NextBillion
## v0.4.0, May 29, 2024
* Remove state check exception when calling methods of NextbillionMapController after the controller is disposed

## v0.3.5, May 7, 2024
* Add result for NextBillion methods

## v0.3.4, May 7, 2024
* Add await for some methods in controller
* Support obtaining the disposed status from the controller

## v0.3.2, Apr 29, 2024
* Update Android NB Maps SDK to 1.1.0
* Update iOS NB Maps framework to 1.1.0

## v0.3.1, Apr 24, 2024
* Throw an exception when calling methods of NextbillionMapController after the controller is disposed

## v0.3.0, Nov 8, 2023
* Update Android NB Maps SDK to 1.0.3

## v0.2.0, Sept 26, 2023
* Update iOS NB Maps framework to 1.0.3
* Update Android NB Maps SDK to 1.0.2
* Support to fit camera into bounds with multi points

## v0.1.6, Sept 15, 2023
* Fix the animateCamera issue
  * When calling controller.animateCamera() within onStyleLoadedCallback 

## v0.1.5, Aug 17, 2023
* Update Android NB Maps SDK to 1.0.0
* Update the default map style

## v0.1.4, Aug 16, 2023
* Update iOS NB Maps framework to 1.0.2
* Support to change the base url of map style url
* Update the default map style

## v0.1.0, July 20, 2023
* Display MapView
  * Camera position
  * Map Click Callback
  * OnMapLongClickCallback
  * MapView Created callback
  * Map Style loaded callback
* Map Options
  * Map Style String
  * Enable Map Compass
  * Enable zoom/scroll/tilt/rotate gestures
  * Enable User Location
  * Config Location Tracking Mode
  * Config Location Render Mode
* Location Component
  * Tracking Current location
  * Get Current location
  * OnLocationUpdate Callback
* Camera API
  * Animate Camera
  * Move Camera
  * OnCameraTrackingDismissedCallback
  * OnCameraTrackingChangedCallback
  * OnCameraIdleCallback
* Annotations View
  * Symbol annotation
  * Line annotation
  * Fill annotation
  * Circle annotation
  * Add Asset Image Symbol
* Query Features
* Customize source & layers
  * GeoJson Source
  * Image Source
  * Raster Source
  * Vector Source
  * Hillshade Layer
  * Fill Layer
  * Line Layer
  * Circle Layer
  * Symbol Layer
  * Raster Layer

## v0.1.4, August 16, 2023
* Update iOS native framework version from 1.0.1 to 1.0.2

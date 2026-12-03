part of "../nb_maps_flutter.dart";

typedef EventChannelCreator = EventChannel Function(String name);

MethodChannel globalChannel =
    const MethodChannel('plugins.flutter.io/nb_maps_flutter');

@visibleForTesting
void setTestingGlobalChannel(MethodChannel channel) {
  globalChannel = channel;
}

/// Formerly imported an SDK offline-pack database from an asset or path.
///
/// Returns `PlatformException(code: 'LEGACY_OFFLINE_UNSUPPORTED')`.
/// Use [RegionalOffline] to download catalog-based offline packages.
Future<void> installOfflineMapTiles(String tilesDb) async {
  await globalChannel.invokeMethod(
    'installOfflineMapTiles',
    <String, dynamic>{
      'tilesdb': tilesDb,
    },
  );
}

enum DragEventType { start, drag, end }

Future<dynamic> setOffline(
  bool offline, {
  String? accessToken,
}) =>
    globalChannel.invokeMethod(
      'setOffline',
      <String, dynamic>{
        'offline': offline,
        'accessToken': accessToken,
      },
    );

Future<void> setHttpHeaders(Map<String, String> headers) {
  return globalChannel.invokeMethod(
    'setHttpHeaders',
    <String, dynamic>{
      'headers': headers,
    },
  );
}

/// Legacy pack merge. Returns `LEGACY_OFFLINE_UNSUPPORTED`.
Future<List<OfflineRegion>> mergeOfflineRegions(
  String path, {
  String? accessToken,
}) async {
  final String regionsJson = await globalChannel.invokeMethod(
        'mergeOfflineRegions',
        <String, dynamic>{
          'path': path,
          'accessToken': accessToken,
        },
      ) ??
      '[]';

  final List<dynamic> regions = json.decode(regionsJson) as List<dynamic>;

  return regions
      .map((region) => OfflineRegion.fromMap(region as Map<String, dynamic>))
      .toList();
}

/// Legacy pack list. Use [RegionalOffline.listInstalledRegions] for installed
/// catalog regions.
Future<List<OfflineRegion>> getListOfRegions({String? accessToken}) async {
  final regionsJson = await globalChannel.invokeMethod<String>(
        'getListOfRegions',
        {'accessToken': accessToken},
      ) ??
      '[]'; // fallback if null

  final List<dynamic> regions = json.decode(regionsJson) as List<dynamic>;

  return regions
      .map((region) => OfflineRegion.fromMap(region as Map<String, dynamic>))
      .toList();
}

/// Legacy metadata update. Returns `LEGACY_OFFLINE_UNSUPPORTED`.
Future<OfflineRegion> updateOfflineRegionMetadata(
  int id,
  Map<String, dynamic> metadata, {
  String? accessToken,
}) async {
  final regionJson = await globalChannel.invokeMethod<String>(
        'updateOfflineRegionMetadata',
        {
          'id': id,
          'accessToken': accessToken,
          'metadata': metadata,
        },
      ) ??
      '{}';

  return OfflineRegion.fromMap(json.decode(regionJson) as Map<String, dynamic>);
}

/// Legacy pack tile limit. Returns `LEGACY_OFFLINE_UNSUPPORTED`.
Future<dynamic> setOfflineTileCountLimit(int limit, {String? accessToken}) =>
    globalChannel.invokeMethod(
      'setOfflineTileCountLimit',
      <String, dynamic>{
        'limit': limit,
        'accessToken': accessToken,
      },
    );

/// Legacy pack deletion. Use [RegionalOffline.controlDownload] for catalog regions.
Future<dynamic> deleteOfflineRegion(int id, {String? accessToken}) =>
    globalChannel.invokeMethod(
      'deleteOfflineRegion',
      <String, dynamic>{
        'id': id,
        'accessToken': accessToken,
      },
    );

/// Formerly started an offline-pack download defined by bounds, zoom, and style.
///
/// Returns `PlatformException(code: 'LEGACY_OFFLINE_UNSUPPORTED')`.
/// Use [RegionalOffline.fetchRegionList] and [RegionalOffline.downloadRegion]
/// for catalog-based downloads.
Future<OfflineRegion> downloadOfflineRegion(
  OfflineRegionDefinition definition, {
  Map<String, dynamic> metadata = const {},
  String? accessToken,
  Function(DownloadRegionStatus event)? onEvent,
  EventChannelCreator? eventChannelCreator,
}) async {
  final String channelName =
      'downloadOfflineRegion_${DateTime.now().microsecondsSinceEpoch}';

  final result = await globalChannel
      .invokeMethod('downloadOfflineRegion', <String, dynamic>{
    'accessToken': accessToken,
    'channelName': channelName,
    'definition': definition.toMap(),
    'metadata': metadata,
    'observe': onEvent != null,
  });

  if (onEvent != null) {
    final EventChannel eventChannel =
        eventChannelCreator?.call(channelName) ?? EventChannel(channelName);

    StreamSubscription<dynamic>? subscription;
    var finished = false;
    void fail(Object error) {
      if (finished) return;
      finished = true;
      subscription?.cancel();
      onEvent(Error(error is PlatformException
          ? error
          : PlatformException(
              code: 'INVALID_EVENT',
              message: 'Invalid offline download event',
              details: error.toString(),
            )));
    }

    subscription = eventChannel.receiveBroadcastStream().listen((data) {
      if (finished) return;
      DownloadRegionStatus status;
      try {
        final jsonData = json.decode(data as String) as Map<String, dynamic>;
        status = switch (jsonData['status']) {
          'start' => InProgress(0),
          'progress' => InProgress((jsonData['progress'] as num).toDouble()),
          'success' => Success(),
          _ => throw const FormatException('Unknown download status'),
        };
      } catch (error) {
        fail(error);
        return;
      }
      if (status is Success) {
        finished = true;
        subscription?.cancel();
      }
      onEvent(status);
    }, onError: fail);
  }
  final decodeResult = json.decode(result as String) as Map<String, dynamic>;
  return OfflineRegion.fromMap(decodeResult);
}

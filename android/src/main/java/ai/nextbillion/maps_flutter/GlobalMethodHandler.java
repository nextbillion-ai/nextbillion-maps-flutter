package ai.nextbillion.maps_flutter;

import android.content.Context;

import androidx.annotation.NonNull;

import java.util.Map;

import ai.nextbillion.maps.net.ConnectivityReceiver;
import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;

final class GlobalMethodHandler implements MethodChannel.MethodCallHandler {
  private final Context context;
  private boolean closed;

  GlobalMethodHandler(@NonNull FlutterPlugin.FlutterPluginBinding binding) {
    context = binding.getApplicationContext();
  }

  void dispose() {
    closed = true;
  }

  @Override
  public void onMethodCall(@NonNull MethodCall call, @NonNull MethodChannel.Result result) {
    if (closed) {
      result.error("ENGINE_DETACHED", "The Flutter engine was detached", null);
      return;
    }
    try {
      switch (call.method) {
        case "installOfflineMapTiles":
        case "mergeOfflineRegions":
        case "setOfflineTileCountLimit":
        case "downloadOfflineRegion":
        case "getListOfRegions":
        case "updateOfflineRegionMetadata":
        case "deleteOfflineRegion":
          result.error("LEGACY_OFFLINE_UNSUPPORTED",
              "Android Maps 3.4.0 removed legacy offline packs. Use RegionalOffline for catalog-based downloads.",
              null);
          break;
        case "setOffline":
          NbMapUtils.getNextbillion(context, call.argument("accessToken"));
          boolean offline = Boolean.TRUE.equals(call.argument("offline"));
          ConnectivityReceiver.instance(context).setConnected(offline ? false : null);
          result.success(null);
          break;
        case "setHttpHeaders":
          NbMapUtils.getNextbillion(context, call.argument("accessToken"));
          Map<String, String> headers = call.argument("headers");
          NbMapHttpRequestUtil.setHttpHeaders(headers, result);
          break;
        default:
          result.notImplemented();
          break;
      }
    } catch (IllegalArgumentException | NullPointerException | ClassCastException error) {
      result.error("INVALID_ARGUMENT", error.getMessage(), null);
    } catch (RuntimeException error) {
      result.error("OFFLINE_ERROR", error.getMessage(), null);
    }
  }
}

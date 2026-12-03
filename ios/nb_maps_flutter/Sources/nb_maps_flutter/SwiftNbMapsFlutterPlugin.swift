import Flutter
import Foundation
import Nbmap
import UIKit

public class SwiftNbMapsFlutterPlugin: NSObject, FlutterPlugin {
    private var channels: [FlutterMethodChannel] = []
    private var regionalOffline: RegionalOfflineHandler?
    private var closed = false

    public static func register(with registrar: FlutterPluginRegistrar) {
        let plugin = SwiftNbMapsFlutterPlugin()
        registrar.publish(plugin)
        plugin.registerChannels(with: registrar)
    }

    private func registerChannels(with registrar: FlutterPluginRegistrar) {
        regionalOffline = RegionalOfflineHandler.registerHandler(with: registrar)
        let instance = NbMapFactory(withRegistrar: registrar)
        registrar.register(instance, withId: "plugins.flutter.io/nb_maps_flutter")

        let channel = FlutterMethodChannel(
            name: "plugins.flutter.io/nb_maps_flutter",
            binaryMessenger: registrar.messenger()
        )

        let nextBillionChannel = FlutterMethodChannel(
            name: "plugins.flutter.io/nextbillion_init",
            binaryMessenger: registrar.messenger()
        )

        channels = [channel, nextBillionChannel]
        nextBillionChannel.setMethodCallHandler { call, result in
            switch call.method {
            case "nextbillion/init_nextbillion":
                if let args = call.arguments as? [String: Any] {
                    if let token = args["accessKey"] as? String? {
                        NGLAccountManager.accessToken = token
                    }

                    let libraryBundle = Bundle(for: SwiftNbMapsFlutterPlugin.self)

                    let version = libraryBundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") ?? "Unknown"
                    let buildNumber = libraryBundle.object(forInfoDictionaryKey: "CFBundleVersion") ?? "Unknown"

                    let crossPlatformInfo = "Flutter-\(version)-\(buildNumber)"
                    NGLAccountManager.crossPlatformInfo = crossPlatformInfo
                }
                result(nil)
            case "nextbillion/init_nextbillion_tile_server":
                if let args = call.arguments as? [String: Any] {
                    guard let server = Convert.tileServer(args["server"]) else {
                        result(FlutterError(code: "INVALID_ARGUMENT", message: "Unknown tile server", details: nil))
                        return
                    }
                    if let token = args["accessKey"] as? String? {
                        NGLAccountManager.accessToken = token
                    }
                    NGLAccountManager.use(server)
                    
                    let libraryBundle = Bundle(for: SwiftNbMapsFlutterPlugin.self)
                   
                    let version = libraryBundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") ?? "Unknown"
                    let buildNumber = libraryBundle.object(forInfoDictionaryKey: "CFBundleVersion") ?? "Unknown"
                 
                    let crossPlatformInfo: String = "Flutter-\(version)-\(buildNumber)"
                    NGLAccountManager.crossPlatformInfo = crossPlatformInfo
                }
                result(nil)
            case "nextbillion/get_access_key":
                result(NGLAccountManager.accessToken)
            case "nextbillion/set_access_key":
                if let args = call.arguments as? [String: Any] {
                    if let token = args["accessKey"] as? String? {
                        NGLAccountManager.accessToken = token
                    }
                }
                result(nil)
            case "nextbillion/get_base_uri":
                result(NGLAccountManager.apiBaseURL()?.absoluteString)
            case "nextbillion/set_base_uri":
                if let args = call.arguments as? [String: Any] {
                    guard let baseUri = args["baseUri"] as? String,
                          let url = URL(string: baseUri),
                          ["http", "https"].contains(url.scheme ?? ""), url.host != nil else {
                        result(FlutterError(code: "INVALID_ARGUMENT", message: "Expected an HTTP(S) baseUri", details: nil))
                        return
                    }
                    NGLAccountManager.setAPIBaseURL(url)
                }
                result(nil)
            case "nextbillion/set_key_header_name":
                let args = call.arguments as? [String: Any]
                NGLAccountManager.apiKeyHeaderName = args?["apiKeyHeaderName"] as? String
                result(nil)
            case "nextbillion/get_key_header_name":
                result(NGLAccountManager.apiKeyHeaderName)
            case "nextbillion/get_nb_id":
                result(NGLAccountManager.nbId)
            case "nextbillion/get_user_id":
                result(NGLAccountManager.userId)
            case "nextbillion/set_user_id":
                if let args = call.arguments as? [String: Any] {
                    if let userId = args["userId"] as? String? {
                        NGLAccountManager.userId = userId
                    }
                }
                result(nil)
            case "nextbillion/predefined_styles":
                let styles = NGLStyle.predefinedStyles()
                var serializableStyles: [[String: Any]] = []
                
                for style in styles {
                    let styleDict: [String: Any] = [
                        "name": style.name,
                        "url": style.url.absoluteString,
                        "version": style.version
                    ]
                    serializableStyles.append(styleDict)
                }
                
                result(serializableStyles)

            case "nextbillion/switch_tile_server":
                // Process-wide configuration; select before constructing maps.
                // Existing MapView cross-provider switching is out of scope.
                guard let args = call.arguments as? [String: Any],
                      let server = Convert.tileServer(args["server"]) else {
                    result(false)
                    return
                }
                NGLAccountManager.use(server)
                result(true)
            default:
                result(FlutterMethodNotImplemented)
            }
        }

        channel.setMethodCallHandler { [weak self] methodCall, result in
            guard let self = self, !self.closed else { return }
            switch methodCall.method {
            case "setHttpHeaders":
                guard let arguments = methodCall.arguments as? [String: Any],
                      let headers = arguments["headers"] as? [String: String]
                else {
                    result(FlutterError(
                        code: "setHttpHeadersError",
                        message: "could not decode arguments",
                        details: nil
                    ))
                    return
                }
                let sessionConfig = URLSessionConfiguration.default
                sessionConfig.httpAdditionalHeaders = headers // your headers here
                NGLNetworkConfiguration.sharedManager.sessionConfiguration = sessionConfig
                result(nil)
            case "installOfflineMapTiles", "mergeOfflineRegions", "setOfflineTileCountLimit",
                 "downloadOfflineRegion", "getListOfRegions", "updateOfflineRegionMetadata",
                 "deleteOfflineRegion":
                result(FlutterError(
                    code: "LEGACY_OFFLINE_UNSUPPORTED",
                    message: "The iOS Maps SDK removed legacy offline packs. Use RegionalOffline for catalog-based downloads.",
                    details: nil
                ))
            default:
                result(FlutterMethodNotImplemented)
            }
        }
    }

    public func detachFromEngine(for registrar: FlutterPluginRegistrar) {
        closed = true
        regionalOffline?.dispose()
        regionalOffline = nil
        channels.forEach { $0.setMethodCallHandler(nil) }
        channels.removeAll()
    }
}

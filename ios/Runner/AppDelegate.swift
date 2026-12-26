import Flutter
import UIKit
#if canImport(WidgetKit)
import WidgetKit
#endif

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private static let widgetChannelName = "dev.smena.app/widget"
  private static let appGroupSuite = "group.dev.smena.app"
  private static let widgetDataKey = "smena_widget_data"

  private var widgetChannel: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let channel = FlutterMethodChannel(
      name: Self.widgetChannelName,
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { (call: FlutterMethodCall, result: @escaping FlutterResult) in
      switch call.method {
      case "updateWidgetData":
        guard
          let args = call.arguments as? [String: Any],
          let json = args["json"] as? String
        else {
          result(
            FlutterError(
              code: "INVALID_ARGS",
              message: "Expected dictionary with string 'json' key",
              details: nil
            )
          )
          return
        }

        if let sharedDefaults = UserDefaults(suiteName: Self.appGroupSuite) {
          sharedDefaults.set(json, forKey: Self.widgetDataKey)
        }
        UserDefaults.standard.set(json, forKey: Self.widgetDataKey)
        Self.reloadWidgets()
        result(true)

      case "refreshWidgets":
        Self.reloadWidgets()
        result(true)

      default:
        result(FlutterMethodNotImplemented)
      }
    }
    widgetChannel = channel
  }

  private static func reloadWidgets() {
    #if canImport(WidgetKit)
    if #available(iOS 14.0, *) {
      WidgetCenter.shared.reloadAllTimelines()
    }
    #endif
  }
}

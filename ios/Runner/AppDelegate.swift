import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let nativeChannel = FlutterMethodChannel(
      name: "com.vaultpass.app/native",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    nativeChannel.setMethodCallHandler { call, result in
      if call.method == "launchExternalUrl" {
        guard let args = call.arguments as? [String: Any],
              let rawUrl = (args["url"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
              rawUrl.count <= 4096,
              (rawUrl.lowercased().hasPrefix("http://") || rawUrl.lowercased().hasPrefix("https://")),
              let url = URL(string: rawUrl) else {
          result(false)
          return
        }
        DispatchQueue.main.async {
          UIApplication.shared.open(url, options: [:]) { opened in
            result(opened)
          }
        }
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
  }
}

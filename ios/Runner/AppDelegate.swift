import Flutter
import UIKit
import UniformTypeIdentifiers

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var flagSecureEnabled = true
  private var privacyOverlay: UIView?
  private var lastCopiedSensitiveText: String?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  override func applicationWillResignActive(_ application: UIApplication) {
    super.applicationWillResignActive(application)
    if flagSecureEnabled {
      showPrivacyOverlay()
    }
  }

  override func applicationDidBecomeActive(_ application: UIApplication) {
    super.applicationDidBecomeActive(application)
    hidePrivacyOverlay()
  }

  private func activeKeyWindow() -> UIWindow? {
    if let w = self.window {
      return w
    }
    return UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap { $0.windows }
      .first { $0.isKeyWindow }
  }

  private func showPrivacyOverlay() {
    guard privacyOverlay == nil, let window = activeKeyWindow() else { return }
    let blur = UIBlurEffect(style: .systemMaterial)
    let view = UIVisualEffectView(effect: blur)
    view.frame = window.bounds
    view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    view.tag = 990421
    window.addSubview(view)
    privacyOverlay = view
  }

  private func hidePrivacyOverlay() {
    privacyOverlay?.removeFromSuperview()
    privacyOverlay = nil
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let nativeChannel = FlutterMethodChannel(
      name: "com.vaultpass.app/native",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    nativeChannel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(FlutterMethodNotImplemented)
        return
      }
      switch call.method {
      case "setFlagSecure":
        let args = call.arguments as? [String: Any]
        let enabled = args?["enabled"] as? Bool ?? true
        DispatchQueue.main.async {
          self.flagSecureEnabled = enabled
          if !enabled {
            self.hidePrivacyOverlay()
          }
          result(nil)
        }

      case "copySensitive":
        guard let args = call.arguments as? [String: Any],
              let text = args["text"] as? String else {
          result(false)
          return
        }
        let clearAfterSec = args["clearAfterSeconds"] as? Int ?? 30
        let typeId: String
        if #available(iOS 14.0, *) {
          typeId = UTType.utf8PlainText.identifier
        } else {
          typeId = "public.utf8-plain-text"
        }
        var options: [UIPasteboard.OptionsKey: Any] = [.localOnly: true]
        if clearAfterSec > 0 && !text.isEmpty {
          options[.expirationDate] = Date().addingTimeInterval(TimeInterval(clearAfterSec))
        }
        DispatchQueue.main.async {
          UIPasteboard.general.setItems([[typeId: text]], options: options)
          self.lastCopiedSensitiveText = text.isEmpty ? nil : text
          result(true)
        }

      case "clearSensitiveClipboardIfUnchanged":
        DispatchQueue.main.async {
          if let expected = self.lastCopiedSensitiveText,
             UIPasteboard.general.string == expected {
            UIPasteboard.general.items = []
          }
          self.lastCopiedSensitiveText = nil
          result(nil)
        }

      case "launchExternalUrl":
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

      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}

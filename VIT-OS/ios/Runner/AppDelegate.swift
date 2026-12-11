import Flutter
import UIKit
import UserNotifications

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
    let channel = FlutterMethodChannel(
      name: "campusos/deadlines",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { call, result in
      let center = UNUserNotificationCenter.current()
      switch call.method {
      case "permission":
        center.requestAuthorization(options: [.alert, .sound]) { _, _ in
          DispatchQueue.main.async { result(nil) }
        }
      case "replace":
        let entries = call.arguments as? [[String: NSNumber]] ?? []
        center.removeAllPendingNotificationRequests()
        if entries.isEmpty { center.removeAllDeliveredNotifications() }
        for entry in entries.prefix(60) {
          guard let id = entry["id"], let at = entry["at"] else { continue }
          let seconds = at.doubleValue / 1000 - Date().timeIntervalSince1970
          guard seconds > 0 else { continue }
          let content = UNMutableNotificationContent()
          content.title = "CampusOS task deadline"
          content.body = "A saved task is due. Open CampusOS to review it."
          content.sound = .default
          let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
          center.add(UNNotificationRequest(identifier: "task-\(id)", content: content, trigger: trigger))
        }
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}

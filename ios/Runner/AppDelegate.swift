import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  private var translator: Translator?
  private var listener: Listener?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    if let screen = window?.rootViewController as? FlutterViewController {
      translator = Translator(screen: screen)
      listener = Listener(messenger: screen.binaryMessenger)
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}

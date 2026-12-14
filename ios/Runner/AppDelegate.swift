import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    CaptureShield.start()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }
}


/// Keeps the app out of screenshots and screen recordings.
///
/// iOS has no switch for this (Android's FLAG_SECURE), so we use the one thing
/// the system already hides from every capture: the inside of a secure text
/// field. The window's layer is moved into that field's content layer, so on
/// screen nothing changes, but a screenshot, a recording or AirPlay mirroring
/// shows a blank screen.
enum CaptureShield {
  private static var shielded = Set<ObjectIdentifier>()

  static func protect(_ window: UIWindow) {
    let id = ObjectIdentifier(window)
    guard !shielded.contains(id) else { return }

    let field = UITextField()
    field.isSecureTextEntry = true
    field.isUserInteractionEnabled = false
    field.translatesAutoresizingMaskIntoConstraints = false
    window.addSubview(field)
    NSLayoutConstraint.activate([
      field.centerXAnchor.constraint(equalTo: window.centerXAnchor),
      field.centerYAnchor.constraint(equalTo: window.centerYAnchor),
    ])

    guard let host = window.layer.superlayer else { field.removeFromSuperview(); return }
    host.addSublayer(field.layer)

    // The secure canvas is the field's first sublayer before iOS 17, its last after.
    let canvas: CALayer?
    if #available(iOS 17.0, *) {
      canvas = field.layer.sublayers?.last
    } else {
      canvas = field.layer.sublayers?.first
    }
    guard let canvas else { return }
    canvas.addSublayer(window.layer)
    shielded.insert(id)
  }

  /// Shields every window of each scene as it becomes active.
  static func start() {
    NotificationCenter.default.addObserver(
      forName: UIScene.didActivateNotification, object: nil, queue: .main
    ) { note in
      guard let scene = note.object as? UIWindowScene else { return }
      scene.windows.forEach(protect)
    }
  }
}

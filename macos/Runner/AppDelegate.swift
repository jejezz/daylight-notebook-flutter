import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  // File open requests from Finder ("Open With", double click, dropping on the Dock icon)
  // (FEATURES.md O-02, lib/core/platform/open_requests.dart). macOS keeps one instance itself;
  // a request that arrives before Dart says it is ready (a cold start from Finder) waits here.
  private var openChannel: FlutterMethodChannel?
  private var pendingPaths: [String] = []
  private var dartReady = false

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }

  /// Called by MainFlutterWindow once the engine exists.
  func attachOpenChannel(to controller: FlutterViewController) {
    let channel = FlutterMethodChannel(
      name: "art.zoomon.daylightnotebook/open",
      binaryMessenger: controller.engine.binaryMessenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { return }
      if call.method == "ready" {
        self.dartReady = true
        result(nil)
        self.deliver()
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
    openChannel = channel
  }

  override func application(_ application: NSApplication, open urls: [URL]) {
    // FlutterAppDelegate forwards this to plugins; keep that.
    super.application(application, open: urls)
    pendingPaths.append(contentsOf: urls.filter { $0.isFileURL }.map { $0.path })
    deliver()
  }

  private func deliver() {
    guard dartReady, let channel = openChannel, !pendingPaths.isEmpty else { return }
    let paths = pendingPaths
    pendingPaths = []
    channel.invokeMethod("open", arguments: paths)
  }
}

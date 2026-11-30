import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
    (NSApp.delegate as? AppDelegate)?.attachOpenChannel(to: flutterViewController)
    SystemFonts.attach(to: flutterViewController)

    super.awakeFromNib()
  }
}

/// Installed font families for the editor font picker (lib/core/platform/system_fonts.dart).
enum SystemFonts {
  static func attach(to controller: FlutterViewController) {
    let channel = FlutterMethodChannel(
      name: "art.zoomon.daylightnotebook/fonts",
      binaryMessenger: controller.engine.binaryMessenger)
    channel.setMethodCallHandler { call, result in
      if call.method == "list" {
        result(list())
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private static func list() -> [[String: Any]] {
    let manager = NSFontManager.shared
    // Families starting with a dot are the system's private ones.
    return manager.availableFontFamilies.filter { !$0.hasPrefix(".") }.map { family in
      let font = manager.font(withFamily: family, traits: [], weight: 5, size: 12)
      let traits = font?.fontDescriptor.symbolicTraits.rawValue ?? 0
      let fixed = font?.isFixedPitch ?? false
      let monoTrait = NSFontDescriptor.SymbolicTraits.monoSpace.rawValue
      return [
        "family": family,
        "name": manager.localizedName(forFamily: family, face: nil),
        "mono": fixed || (traits & monoTrait) != 0,
        // The font class is in the top four bits; 12 is "symbolic".
        "symbol": (traits >> 28) == 12,
      ]
    }
  }
}

import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)

    // Open the data folder in Finder; Process("open") is restricted by the
    // macOS App Sandbox, so use NSWorkspace from the runner instead.
    let platformChannel = FlutterMethodChannel(
      name: "exam_trainer/platform",
      binaryMessenger: flutterViewController.engine.binaryMessenger)
    platformChannel.setMethodCallHandler { call, result in
      if call.method == "openFolder",
        let args = call.arguments as? [String: Any],
        let path = args["path"] as? String {
        let url = URL(fileURLWithPath: path, isDirectory: true)
        if FileManager.default.fileExists(atPath: path) {
          NSWorkspace.shared.open(url)
          result(nil)
        } else {
          result(FlutterError(code: "not_found",
                              message: "The folder does not exist: \(path)",
                              details: nil))
        }
      } else {
        result(FlutterMethodNotImplemented)
      }
    }

    super.awakeFromNib()
  }
}

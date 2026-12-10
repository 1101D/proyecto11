import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController
    // Ventana de 1000x720 centrada; no se puede achicar demasiado.
    self.setContentSize(NSSize(width: 1000, height: 720))
    self.contentMinSize = NSSize(width: 640, height: 520)
    self.title = "Salud al día"
    self.center()

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }
}

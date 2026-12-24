import AppKit

@main
struct NativeIMEIndicatorApplication {
    @MainActor
    static func main() {
        if Diagnostics.runIfRequested() {
            exit(0)
        }

        let application = NSApplication.shared
        let applicationDelegate = AppDelegate()
        application.delegate = applicationDelegate
        application.run()
    }
}

import ApplicationServices
import Foundation

enum Diagnostics {
    static func runIfRequested() -> Bool {
        let arguments = CommandLine.arguments
        if let index = arguments.firstIndex(of: "--login-item"),
           arguments.indices.contains(index + 1) {
            let enabled = arguments[index + 1] == "enabled"
            do {
                try LoginItemManager.setEnabled(enabled)
                print("login_item_action=ok")
            } catch {
                print("login_item_action=failed: \(error.localizedDescription)")
            }
            print("login_item_status=\(LoginItemManager.statusDescription)")
            return true
        }

        guard arguments.contains("--diagnostics") else {
            return false
        }

        let monitor = SystemInputSourceMonitor()
        let state = monitor.currentState()
        let sources = monitor.availableSources()
        let caretSnapshot = AccessibilityCaretLocator().snapshot()
        print("Native IME Indicator diagnostics")
        print("input_source_id=\(state.sourceID)")
        print("input_source_name=\(state.sourceName)")
        print("language=\(state.languageCode)")
        print("caps_lock=\(state.capsLock)")
        print("accessibility_trusted=\(AXIsProcessTrusted())")
        print("login_item_status=\(LoginItemManager.statusDescription)")
        print("focused_editable=\(caretSnapshot.isEditableTextFocused)")
        print("caret_geometry_approximate=\(caretSnapshot.isApproximate)")
        if let rect = caretSnapshot.quartzRect {
            print(
                "caret_rect_quartz=\(Int(rect.minX.rounded())),"
                    + "\(Int(rect.minY.rounded())),"
                    + "\(Int(rect.width.rounded())),"
                    + "\(Int(rect.height.rounded()))"
            )
        }
        print("selectable_sources=\(sources.count)")
        for source in sources {
            print("source=\(source.id) | \(source.name) | \(source.languageCode)")
        }
        return true
    }
}

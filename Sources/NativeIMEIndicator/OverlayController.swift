import AppKit
import IMEIndicatorCore

private final class IndicatorDotView: NSView {
    var fillColor = NSColor.clear {
        didSet {
            needsDisplay = true
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        fillColor.setFill()
        NSBezierPath(ovalIn: bounds).fill()
    }
}

@MainActor
final class OverlayController {
    private struct PanelEntry {
        let panel: NSPanel
        let dotView: IndicatorDotView
    }

    private var entries: [String: PanelEntry] = [:]

    func show(color: RGBAColor, center: CGPoint, diameter: Double) {
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(center) }),
              diameter > 0,
              color.alpha > 0 else {
            hide()
            return
        }

        let targetKey = screenKey(screen)
        let entry = panelEntry(for: screen)
        let dotView = entry.dotView
        let localCenter = CGPoint(
            x: center.x - screen.frame.minX,
            y: center.y - screen.frame.minY
        )
        dotView.frame = CGRect(
            x: localCenter.x - diameter / 2,
            y: localCenter.y - diameter / 2,
            width: diameter,
            height: diameter
        )
        dotView.fillColor = NSColor(
            srgbRed: color.red,
            green: color.green,
            blue: color.blue,
            alpha: color.alpha
        )
        dotView.isHidden = false
        dotView.needsDisplay = true

        for (key, other) in entries where key != targetKey {
            other.dotView.isHidden = true
            other.panel.orderOut(nil)
        }
        if !entry.panel.isVisible {
            entry.panel.orderFrontRegardless()
        }
        entry.panel.displayIfNeeded()
    }

    func hide() {
        for entry in entries.values {
            entry.dotView.isHidden = true
            entry.panel.orderOut(nil)
        }
    }

    func invalidateScreens() {
        for entry in entries.values {
            entry.panel.orderOut(nil)
        }
        entries.removeAll()
    }

    private func panelEntry(for screen: NSScreen) -> PanelEntry {
        let key = screenKey(screen)
        if let existing = entries[key] {
            return existing
        }

        let newPanel = NSPanel(
            contentRect: screen.frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        newPanel.isOpaque = false
        newPanel.backgroundColor = .clear
        newPanel.hasShadow = false
        newPanel.ignoresMouseEvents = true
        newPanel.hidesOnDeactivate = false
        newPanel.isReleasedWhenClosed = false
        newPanel.animationBehavior = .none
        newPanel.level = .statusBar
        newPanel.collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .stationary,
            .ignoresCycle
        ]

        let rootView = NSView(
            frame: CGRect(origin: .zero, size: screen.frame.size)
        )
        let indicatorView = IndicatorDotView(frame: .zero)
        indicatorView.isHidden = true
        rootView.addSubview(indicatorView)
        newPanel.contentView = rootView

        let entry = PanelEntry(panel: newPanel, dotView: indicatorView)
        entries[key] = entry
        return entry
    }

    private func screenKey(_ screen: NSScreen) -> String {
        let frame = screen.frame
        return "\(frame.minX),\(frame.minY),\(frame.width),\(frame.height)"
    }
}

import AppKit
import IMEIndicatorCore
import QuartzCore

@MainActor
final class OverlayController {
    private var panel: NSPanel?
    private var dotLayer: CALayer?
    private var overlayFrame = CGRect.null

    func show(color: RGBAColor, center: CGPoint, diameter: Double) {
        let screensFrame = NSScreen.screens.reduce(CGRect.null) { partial, screen in
            partial.isNull ? screen.frame : partial.union(screen.frame)
        }
        guard !screensFrame.isNull,
              screensFrame.contains(center),
              diameter > 0,
              color.alpha > 0 else {
            hide()
            return
        }

        ensurePanel(frame: screensFrame)
        guard let panel, let dotLayer else {
            return
        }

        let localCenter = CGPoint(
            x: center.x - panel.frame.minX,
            y: center.y - panel.frame.minY
        )
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        dotLayer.bounds = CGRect(x: 0, y: 0, width: diameter, height: diameter)
        dotLayer.position = localCenter
        dotLayer.cornerRadius = diameter / 2
        dotLayer.backgroundColor = NSColor(
            srgbRed: color.red,
            green: color.green,
            blue: color.blue,
            alpha: color.alpha
        ).cgColor
        dotLayer.isHidden = false
        CATransaction.commit()

        if !panel.isVisible {
            panel.orderFrontRegardless()
        }
    }

    func hide() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        dotLayer?.isHidden = true
        CATransaction.commit()
    }

    func invalidateScreens() {
        panel?.orderOut(nil)
        panel = nil
        dotLayer = nil
        overlayFrame = .null
    }

    private func ensurePanel(frame: CGRect) {
        if panel != nil, overlayFrame.equalTo(frame) {
            return
        }
        panel?.orderOut(nil)

        let newPanel = NSPanel(
            contentRect: frame,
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

        let rootView = NSView(frame: CGRect(origin: .zero, size: frame.size))
        rootView.wantsLayer = true
        let layer = CALayer()
        layer.isHidden = true
        layer.zPosition = 1
        rootView.layer?.addSublayer(layer)
        newPanel.contentView = rootView

        panel = newPanel
        dotLayer = layer
        overlayFrame = frame
    }
}

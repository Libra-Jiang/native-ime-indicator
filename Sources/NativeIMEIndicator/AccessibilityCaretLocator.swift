import AppKit
import ApplicationServices
import CoreGraphics
import Foundation
import IMEIndicatorCore

struct CaretSnapshot {
    var quartzRect: CGRect?
    var isEditableTextFocused: Bool
    var isApproximate: Bool

    static let empty = CaretSnapshot(
        quartzRect: nil,
        isEditableTextFocused: false,
        isApproximate: false
    )
}

final class AccessibilityCaretLocator {
    private let systemWideElement = AXUIElementCreateSystemWide()
    private let editableRoles: Set<String> = [
        "AXTextField",
        "AXTextArea",
        "AXSearchField",
        "AXComboBox",
        "AXSecureTextField"
    ]

    init() {
        AXUIElementSetMessagingTimeout(systemWideElement, 0.12)
    }

    func snapshot() -> CaretSnapshot {
        guard AXIsProcessTrusted(),
              let focusedElement = focusedElement() else {
            return .empty
        }
        AXUIElementSetMessagingTimeout(focusedElement, 0.12)

        let role = stringAttribute(focusedElement, kAXRoleAttribute) ?? ""
        let editableAttribute = boolAttribute(
            focusedElement,
            kAXIsEditableAttribute
        ) ?? false
        let isEditable = editableAttribute || editableRoles.contains(role)
        guard isEditable else {
            return .empty
        }

        if let range = selectedRange(focusedElement),
           let rect = caretRect(in: focusedElement, selectedRange: range) {
            return CaretSnapshot(
                quartzRect: rect,
                isEditableTextFocused: true,
                isApproximate: false
            )
        }
        if let frame = elementFrame(focusedElement),
           let rect = IndicatorPlacement.controlFallbackCaretRect(for: frame) {
            return CaretSnapshot(
                quartzRect: rect,
                isEditableTextFocused: true,
                isApproximate: true
            )
        }
        return CaretSnapshot(
            quartzRect: nil,
            isEditableTextFocused: true,
            isApproximate: false
        )
    }

    private func focusedElement() -> AXUIElement? {
        if let application = NSWorkspace.shared.frontmostApplication {
            let applicationElement = AXUIElementCreateApplication(
                application.processIdentifier
            )
            AXUIElementSetMessagingTimeout(applicationElement, 0.12)
            if let element = focusedElement(in: applicationElement) {
                return element
            }
        }
        return focusedElement(in: systemWideElement)
    }

    private func focusedElement(in container: AXUIElement) -> AXUIElement? {
        var rawValue: CFTypeRef?
        guard AXUIElementCopyAttributeValue(
            container,
            kAXFocusedUIElementAttribute as CFString,
            &rawValue
        ) == .success,
              let rawValue,
              CFGetTypeID(rawValue) == AXUIElementGetTypeID() else {
            return nil
        }
        return unsafeBitCast(rawValue, to: AXUIElement.self)
    }

    private func elementFrame(_ element: AXUIElement) -> CGRect? {
        if let rawValue = attribute(element, "AXFrame"),
           CFGetTypeID(rawValue) == AXValueGetTypeID() {
            var rect = CGRect.zero
            if AXValueGetValue(
                unsafeBitCast(rawValue, to: AXValue.self),
                .cgRect,
                &rect
            ) {
                return rect
            }
        }

        guard let positionValue = attribute(element, kAXPositionAttribute),
              let sizeValue = attribute(element, kAXSizeAttribute),
              CFGetTypeID(positionValue) == AXValueGetTypeID(),
              CFGetTypeID(sizeValue) == AXValueGetTypeID() else {
            return nil
        }
        var position = CGPoint.zero
        var size = CGSize.zero
        guard AXValueGetValue(
            unsafeBitCast(positionValue, to: AXValue.self),
            .cgPoint,
            &position
        ),
              AXValueGetValue(
                  unsafeBitCast(sizeValue, to: AXValue.self),
                  .cgSize,
                  &size
              ) else {
            return nil
        }
        return CGRect(origin: position, size: size)
    }

    private func selectedRange(_ element: AXUIElement) -> CFRange? {
        guard let rawValue = attribute(element, kAXSelectedTextRangeAttribute),
              CFGetTypeID(rawValue) == AXValueGetTypeID() else {
            return nil
        }
        let value = unsafeBitCast(rawValue, to: AXValue.self)
        var range = CFRange(location: 0, length: 0)
        guard AXValueGetValue(value, .cfRange, &range) else {
            return nil
        }
        return range
    }

    private func caretRect(
        in element: AXUIElement,
        selectedRange: CFRange
    ) -> CGRect? {
        let anchor = selectedRange.location + selectedRange.length
        if selectedRange.length == 0,
           let zeroRect = rangeBounds(element, location: anchor, length: 0),
           zeroRect.width <= 8 {
            return CGRect(
                x: zeroRect.minX,
                y: zeroRect.minY,
                width: 1,
                height: zeroRect.height
            )
        }

        if anchor > 0,
           let previousRect = rangeBounds(element, location: anchor - 1, length: 1) {
            return CGRect(
                x: previousRect.maxX - 0.5,
                y: previousRect.minY,
                width: 1,
                height: previousRect.height
            )
        }

        if let nextRect = rangeBounds(element, location: anchor, length: 1) {
            return CGRect(
                x: nextRect.minX,
                y: nextRect.minY,
                width: 1,
                height: nextRect.height
            )
        }
        return nil
    }

    private func rangeBounds(
        _ element: AXUIElement,
        location: Int,
        length: Int
    ) -> CGRect? {
        guard location >= 0, length >= 0 else {
            return nil
        }
        var range = CFRange(location: location, length: length)
        guard let parameter = AXValueCreate(.cfRange, &range) else {
            return nil
        }

        var rawValue: CFTypeRef?
        guard AXUIElementCopyParameterizedAttributeValue(
            element,
            kAXBoundsForRangeParameterizedAttribute as CFString,
            parameter,
            &rawValue
        ) == .success,
              let rawValue,
              CFGetTypeID(rawValue) == AXValueGetTypeID() else {
            return nil
        }

        let value = unsafeBitCast(rawValue, to: AXValue.self)
        var rect = CGRect.zero
        guard AXValueGetValue(value, .cgRect, &rect),
              IndicatorPlacement.isUsableCaretRect(rect) else {
            return nil
        }
        return rect
    }

    private func attribute(
        _ element: AXUIElement,
        _ name: String
    ) -> CFTypeRef? {
        var rawValue: CFTypeRef?
        guard AXUIElementCopyAttributeValue(
            element,
            name as CFString,
            &rawValue
        ) == .success else {
            return nil
        }
        return rawValue
    }

    private func stringAttribute(
        _ element: AXUIElement,
        _ name: String
    ) -> String? {
        attribute(element, name) as? String
    }

    private func boolAttribute(
        _ element: AXUIElement,
        _ name: String
    ) -> Bool? {
        guard let value = attribute(element, name) else {
            return nil
        }
        return (value as? NSNumber)?.boolValue ?? (value as? Bool)
    }
}

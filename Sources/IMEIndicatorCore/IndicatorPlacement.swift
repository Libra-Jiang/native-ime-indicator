import CoreGraphics

public enum IndicatorPlacement {
    public static func mouseCenter(
        pointer: CGPoint,
        configuration: FollowConfiguration
    ) -> CGPoint {
        CGPoint(
            x: pointer.x + configuration.offsetX,
            y: pointer.y - configuration.offsetY
        )
    }

    public static func caretCenter(
        caretRectAppKit: CGRect,
        configuration: FollowConfiguration
    ) -> CGPoint {
        CGPoint(
            x: caretRectAppKit.midX + configuration.offsetX,
            y: caretRectAppKit.minY - configuration.offsetY
        )
    }

    public static func appKitRect(
        fromQuartz rect: CGRect,
        primaryScreenHeight: CGFloat
    ) -> CGRect {
        CGRect(
            x: rect.minX,
            y: primaryScreenHeight - rect.maxY,
            width: rect.width,
            height: rect.height
        )
    }

    public static func isUsableCaretRect(_ rect: CGRect) -> Bool {
        rect.minX.isFinite &&
            rect.minY.isFinite &&
            rect.width.isFinite &&
            rect.height.isFinite &&
            rect.height >= 4 &&
            rect.height <= 400 &&
            rect.width <= 4_000 &&
            abs(rect.minX) < 100_000 &&
            abs(rect.minY) < 100_000
    }
}

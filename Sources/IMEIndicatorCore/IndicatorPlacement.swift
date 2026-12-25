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

    public static func controlFallbackCaretRect(for frame: CGRect) -> CGRect? {
        guard frame.minX.isFinite,
              frame.minY.isFinite,
              frame.width.isFinite,
              frame.height.isFinite,
              frame.width >= 8,
              frame.height >= 12,
              frame.width <= 12_000,
              frame.height <= 12_000,
              abs(frame.minX) < 100_000,
              abs(frame.minY) < 100_000 else {
            return nil
        }

        let markerHeight = min(16, max(8, frame.height - 12))
        let horizontalInset = min(12, max(6, frame.width * 0.02))
        let verticalInset = min(10, max(4, (frame.height - markerHeight) / 2))
        return CGRect(
            x: frame.minX + horizontalInset,
            y: frame.minY + verticalInset,
            width: 1,
            height: markerHeight
        )
    }
}

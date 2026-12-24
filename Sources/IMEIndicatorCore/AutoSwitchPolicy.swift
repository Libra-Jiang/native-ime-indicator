import Foundation

public enum AutoSwitchTrigger: Equatable, Sendable {
    case enteredText
    case leftText
}

public struct FocusTransitionTracker: Equatable, Sendable {
    public private(set) var stableState: Bool
    private var pendingState: Bool?
    private var pendingSince: TimeInterval?

    public init(initialState: Bool = false) {
        stableState = initialState
    }

    public mutating func reset(initialState: Bool = false) {
        stableState = initialState
        pendingState = nil
        pendingSince = nil
    }

    public mutating func update(
        isEditable: Bool,
        at time: TimeInterval,
        settleDelay: TimeInterval = 0.12
    ) -> AutoSwitchTrigger? {
        guard isEditable != stableState else {
            pendingState = nil
            pendingSince = nil
            return nil
        }

        if pendingState != isEditable {
            pendingState = isEditable
            pendingSince = time
        }

        guard let pendingSince,
              time - pendingSince >= max(settleDelay, 0) else {
            return nil
        }

        stableState = isEditable
        pendingState = nil
        self.pendingSince = nil
        return isEditable ? .enteredText : .leftText
    }
}

import AppIntents
import Foundation
import WidgetKit

private func advanceWidgetCard(by step: Int) {
    let now = Date()
    let snapshot = SubscriptionStore.loadSnapshot(reference: now)
    let deckCount = max(1, snapshot.widgetItems.count + 1)

    let state = SubscriptionStore.loadWidgetFlipState()
    let autoReset = snapshot.settings.autoResetSeconds

    let effectiveIndex: Int
    if deckCount <= 1 {
        effectiveIndex = 0
    } else if state.currentIndex != 0,
              autoReset > 0,
              state.lastFlippedAt > 0,
              now.timeIntervalSince1970 - state.lastFlippedAt >= Double(autoReset) {
        effectiveIndex = 0
    } else {
        effectiveIndex = ((state.currentIndex % deckCount) + deckCount) % deckCount
    }

    let nextIndex = deckCount > 1 ? ((effectiveIndex + step) % deckCount + deckCount) % deckCount : 0
    let newState = WidgetFlipState(
        currentIndex: nextIndex,
        lastFlippedAt: now.timeIntervalSince1970
    )
    SubscriptionStore.saveWidgetFlipState(newState)
    WidgetCenter.shared.reloadTimelines(ofKind: "SubBoardWidget")
    WidgetCenter.shared.reloadAllTimelines()
}

public struct NextCardIntent: AppIntent {
    public static let title: LocalizedStringResource = "Next Subscription Card"
    public static let description = IntentDescription("Flips the SubBoard card stack to the next subscription card.")

    public init() {}

    public func perform() async throws -> some IntentResult {
        advanceWidgetCard(by: 1)
        return .result()
    }
}

public struct SelectBackCard1Intent: AppIntent {
    public static let title: LocalizedStringResource = "Select Middle Back Card"
    public static let description = IntentDescription("Brings the middle peeking subscription card to the front.")

    public init() {}

    public func perform() async throws -> some IntentResult {
        advanceWidgetCard(by: 1)
        return .result()
    }
}

public struct SelectBackCard2Intent: AppIntent {
    public static let title: LocalizedStringResource = "Select Top Back Card"
    public static let description = IntentDescription("Brings the top peeking subscription card to the front.")

    public init() {}

    public func perform() async throws -> some IntentResult {
        advanceWidgetCard(by: 2)
        return .result()
    }
}

public struct ResetFrontCardIntent: AppIntent {
    public static let title: LocalizedStringResource = "Reset Front Card"
    public static let description = IntentDescription("Returns the SubBoard card stack to the default front card.")

    public init() {}

    public func perform() async throws -> some IntentResult {
        let resetState = WidgetFlipState(currentIndex: 0, lastFlippedAt: 0)
        SubscriptionStore.saveWidgetFlipState(resetState)
        WidgetCenter.shared.reloadTimelines(ofKind: "SubBoardWidget")
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

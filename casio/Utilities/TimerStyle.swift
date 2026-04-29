import SwiftUI

enum TimerStyle {
    static let panelSpacing: CGFloat = 0
    static let panelPadding: CGFloat = 16
    static let panelWidth: CGFloat = 320
    static let panelMinHeight: CGFloat = 220

    static let controlsSpacing: CGFloat = 14
    static let compactControlsSpacing: CGFloat = 8

    static let displayFont = Font.system(size: 44, weight: .medium, design: .rounded)
    static let separatorBaselineOffset: CGFloat = 5
    static let timeSegmentSpacing: CGFloat = 2
    static let timeSegmentWidth: CGFloat = 58
    static let separatorWidth: CGFloat = 20
    static let displayWidth: CGFloat = 3 * timeSegmentWidth + 2 * separatorWidth + 4 * timeSegmentSpacing

    // Apple-palette circle button colors
    static let playButtonColor = Color(red: 0.0, green: 0.478, blue: 1.0) // Apple system blue #007AFF
    static let pauseButtonColor = Color(red: 0.8, green: 0.64, blue: 0.08) // Muted golden yellow, Apple-palette adjacent
    static let discardButtonColor = Color(red: 0.56, green: 0.56, blue: 0.58) // Neutral gray
}

private struct TimeSegmentTextStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(TimerStyle.displayFont)
            .monospacedDigit()
            .frame(width: TimerStyle.timeSegmentWidth)
    }
}

private struct TimeSeparatorTextStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(TimerStyle.displayFont)
            .foregroundStyle(.secondary)
            .baselineOffset(TimerStyle.separatorBaselineOffset)
    }
}

extension View {
    func timerPanelStyle() -> some View {
        padding(.horizontal, TimerStyle.panelPadding)
            .padding(.top, TimerStyle.panelPadding)
            .frame(width: TimerStyle.panelWidth)
            .frame(minHeight: TimerStyle.panelMinHeight, alignment: .top)
    }

    func timeSegmentTextStyle() -> some View {
        modifier(TimeSegmentTextStyle())
    }

    func timeSeparatorTextStyle() -> some View {
        modifier(TimeSeparatorTextStyle())
    }
}

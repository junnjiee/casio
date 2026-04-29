import SwiftUI

struct WorkTitleView: View {
    @Binding var title: String
    let fallbackTitle: String
    let isEditing: Bool

    var body: some View {
        if isEditing {
            TextField("What are you working on?", text: $title)
                .textFieldStyle(.roundedBorder)
                .multilineTextAlignment(.center)
                .frame(width: TimerStyle.displayWidth)
        } else {
            Text(calendarEventTitle(from: title, fallback: fallbackTitle))
                .font(.body)
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .frame(maxWidth: .infinity)
        }
    }
}

import SwiftUI

public struct TimeHorizonPicker: View {
    @Binding public var selection: TimeHorizon
    
    public init(selection: Binding<TimeHorizon>) {
        self._selection = selection
    }
    
    public var body: some View {
        HStack(spacing: 4) {
            ForEach(TimeHorizon.allCases) { horizon in
                Button {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.75)) {
                        selection = horizon
                    }
                } label: {
                    Text(horizon.rawValue)
                        .font(.system(size: 11, weight: selection == horizon ? .bold : .medium))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            selection == horizon
                            ? Color.accentColor.opacity(0.85)
                            : Color.clear
                        )
                        .foregroundColor(selection == horizon ? .white : .secondary)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(
            Capsule()
                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.7))
        )
        .overlay(
            Capsule()
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
        )
    }
}

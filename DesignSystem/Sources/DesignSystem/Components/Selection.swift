import SwiftUI

/// M3 radio (DESIGN "Radio"): 20pt, 2pt on-surface-variant ring; on: primary ring with a primary dot.
public struct RadioIndicator: View {
    private let isOn: Bool
    public init(isOn: Bool) { self.isOn = isOn }
    public var body: some View {
        ZStack {
            Circle().strokeBorder(isOn ? AppColor.primary : AppColor.onSurfaceVariant, lineWidth: 2)
            if isOn { Circle().fill(AppColor.primary).padding(5) }
        }
        .frame(width: 20, height: 20)
        .accessibilityHidden(true)
    }
}

/// M3 checkbox (DESIGN "Checkbox"): 18pt, 2pt corners, 2pt on-surface-variant border; on: primary with a white tick.
/// `isRound`: the 22pt round selection check of card selection mode (Wishlist).
public struct CheckboxIndicator: View {
    private let isOn: Bool
    private let isRound: Bool

    public init(isOn: Bool, isRound: Bool = false) {
        self.isOn = isOn
        self.isRound = isRound
    }

    public var body: some View {
        let size: CGFloat = isRound ? Tokens.Component.SelectionCheck.size : 18
        let shape = RoundedRectangle(cornerRadius: isRound ? size / 2 : 2)
        shape
            .fill(isOn ? AppColor.primary : Color.clear)
            .overlay { if !isOn { shape.strokeBorder(AppColor.onSurfaceVariant, lineWidth: 2) } }
            .overlay {
                if isOn {
                    Image(systemName: Icon.check).font(.system(size: isRound ? Tokens.Component.SelectionCheck.tick : 12, weight: .bold)).foregroundStyle(AppColor.onPrimary)
                }
            }
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// M3 switch (DESIGN "Switch"): 52×32 track. Off: surface-container-highest, 2pt outline border, 16pt outline knob.
/// On: primary track, 24pt on-primary knob. `Toggle(...).toggleStyle(.tripSwitch)`.
public struct TripSwitchStyle: ToggleStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View { TripSwitch(configuration: configuration) }
}

private struct TripSwitch: View {
    let configuration: ToggleStyleConfiguration
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button {
            withAnimation(Motion.standard(reduceMotion: reduceMotion, duration: Motion.short4)) { configuration.isOn.toggle() }
        } label: {
            HStack(spacing: Spacing.lg) {
                configuration.label.frame(maxWidth: .infinity, alignment: .leading)
                ZStack(alignment: configuration.isOn ? .trailing : .leading) {
                    Capsule().fill(configuration.isOn ? AppColor.primary : AppColor.surfaceContainerHighest)
                        .overlay { if !configuration.isOn { Capsule().strokeBorder(AppColor.outline, lineWidth: 2) } }
                    Circle()
                        .fill(configuration.isOn ? AppColor.onPrimary : AppColor.outline)
                        .frame(width: configuration.isOn ? 24 : 16, height: configuration.isOn ? 24 : 16)
                        .padding(.horizontal, configuration.isOn ? 4 : 8)
                }
                .frame(width: 52, height: 32)
                .opacity(isEnabled ? 1 : 0.38)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }
}

extension ToggleStyle where Self == TripSwitchStyle {
    public static var tripSwitch: TripSwitchStyle { TripSwitchStyle() }
}

#Preview("Selection") {
    VStack(spacing: Spacing.lg) {
        HStack(spacing: Spacing.lg) {
            RadioIndicator(isOn: true)
            RadioIndicator(isOn: false)
            CheckboxIndicator(isOn: true)
            CheckboxIndicator(isOn: false)
            CheckboxIndicator(isOn: true, isRound: true)
        }
        Toggle("Nhắc ghi chi", isOn: .constant(true)).toggleStyle(.tripSwitch)
        Toggle("Nhắc ghi chi", isOn: .constant(false)).toggleStyle(.tripSwitch)
    }
    .padding()
}

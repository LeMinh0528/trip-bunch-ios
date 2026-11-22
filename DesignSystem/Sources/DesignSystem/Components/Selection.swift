import SwiftUI

/// 20pt radio (DESIGN "Radio"): teal fill with white inner ring when on.
public struct RadioIndicator: View {
    private let isOn: Bool
    public init(isOn: Bool) { self.isOn = isOn }
    public var body: some View {
        ZStack {
            Circle().stroke(isOn ? AppColor.primary : AppColor.controlStroke, lineWidth: 1.5)
            if isOn { Circle().fill(AppColor.primary).padding(4) }
        }
        .frame(width: 20, height: 20)
        .accessibilityHidden(true)
    }
}

/// 20pt checkbox, 6pt corners, white tick when on.
public struct CheckboxIndicator: View {
    private let isOn: Bool
    public init(isOn: Bool) { self.isOn = isOn }
    public var body: some View {
        RoundedRectangle(cornerRadius: 6)
            .fill(isOn ? AppColor.primary : Color.clear)
            .overlay { RoundedRectangle(cornerRadius: 6).stroke(isOn ? AppColor.primary : AppColor.controlStroke, lineWidth: 1.5) }
            .overlay { if isOn { Image(systemName: Icon.check).font(.system(size: 11, weight: .bold)).foregroundStyle(Color.white) } }
            .frame(width: 20, height: 20)
            .accessibilityHidden(true)
    }
}

#Preview("Selection") {
    HStack(spacing: Spacing.lg) {
        RadioIndicator(isOn: true)
        RadioIndicator(isOn: false)
        CheckboxIndicator(isOn: true)
        CheckboxIndicator(isOn: false)
    }
    .padding()
}

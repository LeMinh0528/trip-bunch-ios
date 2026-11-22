import CoreModel
import CoreModelUI
import DesignSystem
import SwiftUI

/// One row of 8 icons (selected one first) + a grid button opening the full picker (SCR-004).
struct IconQuickRow: View {
    let selected: TripIconKey
    let onSelect: (TripIconKey) -> Void
    let onShowAll: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            FieldLabel(tr("trf_field_icon"))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Spacing.sm) {
                    ForEach(items, id: \.self) { icon in
                        IconCell(icon: icon, isSelected: icon == selected, showsLabel: false) { onSelect(icon) }
                    }
                    Button(action: onShowAll) {
                        Image(systemName: Icon.grid)
                            .frame(width: 44, height: 44)
                            .foregroundStyle(AppColor.onPrimaryContainer)
                            .background(AppColor.primaryContainer, in: RoundedRectangle(cornerRadius: Radius.icon))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(tr("trf_icon_more"))
                }
            }
        }
    }

    private var items: [TripIconKey] {
        let quick = TripIconKey.quickPicks
        return quick.contains(selected) ? quick : [selected] + quick.prefix(7)
    }
}

/// Full-height picker: 40 icons in 4 groups; tapping selects and closes.
struct IconPickerSheet: View {
    let selected: TripIconKey
    let onSelect: (TripIconKey) -> Void
    let onClose: () -> Void

    var body: some View {
        SheetScaffold(tr("trf_icon_picker_title"), onClose: onClose) {
            ForEach(TripIconKey.Group.allCases, id: \.self) { group in
                SectionHeader(group.label)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: Spacing.sm)], spacing: Spacing.sm) {
                    ForEach(TripIconKey.allCases.filter { $0.group == group }, id: \.self) { icon in
                        IconCell(icon: icon, isSelected: icon == selected, showsLabel: true) { onSelect(icon) }
                    }
                }
            }
        }
    }
}

private struct IconCell: View {
    let icon: TripIconKey
    let isSelected: Bool
    let showsLabel: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: Spacing.xs) {
                Image(systemName: icon.symbol).font(.system(size: 18, weight: .medium))
                if showsLabel { Text(icon.label).typeStyle(.micro).lineLimit(2).multilineTextAlignment(.center) }
            }
            .frame(minWidth: 44, minHeight: 44)
            .frame(maxWidth: showsLabel ? .infinity : nil, minHeight: showsLabel ? 64 : 44)
            .padding(.horizontal, showsLabel ? Spacing.xs : 0)
            .foregroundStyle(isSelected ? AppColor.onPrimary : AppColor.onPrimaryContainer)
            .background(isSelected ? AppColor.primary : AppColor.surface, in: RoundedRectangle(cornerRadius: Radius.icon))
            .overlay { if !isSelected { RoundedRectangle(cornerRadius: Radius.icon).stroke(AppColor.outline, lineWidth: 1) } }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(icon.label)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview("Icon picker") {
    VStack {
        IconQuickRow(selected: .christmas, onSelect: { _ in }, onShowAll: {}).padding()
        IconPickerSheet(selected: .plane, onSelect: { _ in }, onClose: {})
    }
}

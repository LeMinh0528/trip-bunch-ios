import CoreModel
import CoreModelUI
import DesignSystem
import SwiftUI

/// One row of 8 icons (selected one first) + a grid button opening the full picker (SCR-004).
struct IconQuickRow: View {
    let items: [TripIconKey]
    let selected: TripIconKey
    let color: TripColorKey
    let onSelect: (TripIconKey) -> Void
    let onShowAll: () -> Void

    var body: some View {
        // wireframe SCR-004: 9 equal columns (8 icons + grid) 4pt apart, square tiles as wide as a column (radius 10,
        // glyph 16), all on the trip colour; selected = 2pt primary ring; the grid cell white with an outline.
        VStack(alignment: .leading, spacing: Spacing.xs) {
            FieldLabel(tr("trf_field_icon"))
            HStack(spacing: Spacing.xs) {
                ForEach(items.prefix(8), id: \.self) { icon in
                    Button { onSelect(icon) } label: {
                        cell(Image(systemName: icon.symbol), ink: AppColor.tripGlyph(color), fill: AppColor.tripContainer(color),
                             isSelected: icon == selected)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(icon.label)
                    .accessibilityAddTraits(icon == selected ? .isSelected : [])
                }
                Button(action: onShowAll) {
                    cell(Image(systemName: Icon.grid), ink: AppColor.onSurfaceVariant, fill: AppColor.card, isSelected: false, outlined: true)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tr("trf_icon_see_all"))
            }
        }
    }

    private func cell(_ image: Image, ink: Color, fill: Color, isSelected: Bool, outlined: Bool = false) -> some View {
        typealias Tile = Tokens.TripIcon.Sizes.FormTile
        let shape = RoundedRectangle(cornerRadius: Tile.radius)
        return image
            .font(.system(size: Tile.glyph))
            .foregroundStyle(ink)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .aspectRatio(1, contentMode: .fit)
            .background(fill, in: shape)
            .overlay {
                if isSelected { shape.strokeBorder(AppColor.primary, lineWidth: 2) }
                else if outlined { shape.strokeBorder(AppColor.outlineVariant, lineWidth: 1) }
            }
            .frame(minHeight: TouchTarget.minimum)
            .contentShape(Rectangle())
    }
}

/// Full-height picker: 40 icons in 4 groups; tapping selects and closes.
struct IconPickerSheet: View {
    let selected: TripIconKey
    let color: TripColorKey
    let onSelect: (TripIconKey) -> Void
    let onClose: () -> Void

    var body: some View {
        SheetScaffold(tr("trf_icon_sheet_title"), onClose: onClose) {
            ForEach(TripIconKey.Group.allCases, id: \.self) { group in
                SectionHeader(group.label)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Spacing.sm), count: 4), spacing: Spacing.sm) {
                    ForEach(TripIconKey.allCases.filter { $0.group == group }, id: \.self) { icon in
                        IconCell(icon: icon, color: color, isSelected: icon == selected) { onSelect(icon) }
                    }
                }
            }
        }
    }
}

/// Cell of the full picker (wireframe `.pick > span`): surface tile (dark surface-container-high), 16pt corners, the
/// 40pt trip-icon tile over an 11pt label; selected = secondary-container with a 2pt primary ring.
private struct IconCell: View {
    let icon: TripIconKey
    let color: TripColorKey
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.lg)
        Button(action: action) {
            VStack(spacing: Spacing.xs) {
                TripIconBadge(icon: icon, color: color, size: .picker)
                Text(icon.label).typeStyle(.labelSmall).lineLimit(2).multilineTextAlignment(.center)
            }
            .padding(.top, 10)
            .padding(.bottom, Spacing.sm)
            .padding(.horizontal, Spacing.xs)
            .frame(maxWidth: .infinity, minHeight: TouchTarget.minimum)
            .foregroundStyle(isSelected ? AppColor.onPrimaryContainer : AppColor.onSurfaceVariant)
            .background(isSelected ? AppColor.secondaryContainer : AppColor.pickerCell, in: shape)
            .overlay { if isSelected { shape.strokeBorder(AppColor.primary, lineWidth: 2) } }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(icon.label)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview("Icon picker") {
    VStack {
        IconQuickRow(items: [.christmas] + TripIconKey.quickPicks.prefix(7), selected: .christmas, color: .blue, onSelect: { _ in }, onShowAll: {}).padding()
        IconPickerSheet(selected: .plane, color: .blue, onSelect: { _ in }, onClose: {})
    }
}

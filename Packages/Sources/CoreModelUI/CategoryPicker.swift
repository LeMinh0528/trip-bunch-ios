import CoreModel
import DesignSystem
import SwiftUI

/// "Danh mục — Tất cả ›" + one row of frequent categories; the selected one is moved to the front (FR-EXP-02).
/// Cells ≥ 72pt, 8pt apart (`adaptation.categoryGrid`): 4 tiles, a 5th (Mua sắm) when the row is wide enough (430pt
/// screens). Accessibility text sizes (200 %): the 4 tiles in 2 columns, icon left of the name (11-adapt).
public struct CategoryQuickRow: View {
    private typealias G = Tokens.Adaptation.CategoryGrid

    private let selected: ExpenseCategory
    private let onSelect: (ExpenseCategory) -> Void
    private let onShowAll: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var width: CGFloat = 0

    public init(selected: ExpenseCategory, onSelect: @escaping (ExpenseCategory) -> Void, onShowAll: @escaping () -> Void) {
        self.selected = selected
        self.onSelect = onSelect
        self.onShowAll = onShowAll
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            FieldLabel(tr("flt_category")) {
                Button(action: onShowAll) {
                    HStack(spacing: 2) {
                        Text(tr("exf_category_all"))
                        Image(systemName: Icon.chevronRight).font(.system(size: ComponentSize.iconChip))
                    }
                    .typeStyle(.labelLarge)
                    .foregroundStyle(AppColor.primary)
                }
                .buttonStyle(.plain)
            }
            let isLarge = typeSize.isAccessibilitySize
            // columns = ⌊(W + gap) / (minCell + gap)⌋, at least 4.
            let fit = max(4, min(5, Int((width + G.gap) / (G.minCell + G.gap))))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: G.gap), count: isLarge ? 2 : fit), spacing: G.gap) {
                ForEach(items(isLarge ? 4 : fit), id: \.self) { category in
                    // One line in the form row ("Accommod…"); detail screens show the full name.
                    CategoryCell(
                        category: category, isSelected: category == selected, lineLimit: isLarge ? 2 : 1, isRow: isLarge
                    ) { onSelect(category) }
                }
            }
            .background(GeometryReader { proxy in
                Color.clear
                    .onAppear { width = proxy.size.width }
                    .onChange(of: proxy.size.width) { width = $0 }
            })
        }
    }

    /// The selected category always leads the row (wireframe 05 SCR-011); the 5th tile is Mua sắm (wireframe 11).
    private func items(_ count: Int) -> [ExpenseCategory] {
        [selected] + (ExpenseCategory.quickRow + [.shopping]).filter { $0 != selected }.prefix(count - 1)
    }
}

/// Full-height sheet with the 25 categories in 5 groups. `allTitle` adds the "Tất cả danh mục" row (filters).
public struct CategoryPickerSheet: View {
    private let selected: ExpenseCategory?
    private let allTitle: String?
    private let onSelect: (ExpenseCategory?) -> Void
    private let onClose: () -> Void

    public init(
        selected: ExpenseCategory?, allTitle: String? = nil,
        onSelect: @escaping (ExpenseCategory?) -> Void, onClose: @escaping () -> Void
    ) {
        self.selected = selected
        self.allTitle = allTitle
        self.onSelect = onSelect
        self.onClose = onClose
    }

    public var body: some View {
        SheetScaffold(tr("common_category_pick"), onClose: onClose) {
            if let allTitle {
                Chip(allTitle, isSelected: selected == nil) { onSelect(nil) }
            }
            ForEach(ExpenseCategory.Group.allCases, id: \.self) { group in
                SectionHeader(group.label)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 5), spacing: 6) {
                    ForEach(ExpenseCategory.allCases.filter { $0.group == group }, id: \.self) { category in
                        CategoryCell(category: category, isSelected: category == selected) { onSelect(category) }
                    }
                }
            }
        }
    }
}

/// Category tile (DESIGN "Ô danh mục"): filter-chip logic as a 12pt tile — 24pt icon over a Label Medium name,
/// outline-variant border; selected: secondary-container, no border, filled icon. `isRow`: icon left of the name
/// (quick row at accessibility text sizes).
private struct CategoryCell: View {
    let category: ExpenseCategory
    let isSelected: Bool
    var lineLimit = 3
    var isRow = false
    let action: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.md)
        Button(action: action) {
            let layout = isRow ? AnyLayout(HStackLayout(spacing: Spacing.sm)) : AnyLayout(VStackLayout(spacing: Spacing.xs))
            layout {
                Image(systemName: category.symbol)
                    .font(.system(size: ComponentSize.icon))
                    .symbolVariant(isSelected ? .fill : .none)
                    .frame(height: ComponentSize.icon)  // SF Symbols differ in height: keep every tile the same
                // `.cats > span`: 11–12px labels wrapping up to 3 lines (sheet), tiles top-aligned.
                Text(category.label).typeStyle(.labelSmall).lineLimit(lineLimit)
                    .multilineTextAlignment(isRow ? .leading : .center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            // wireframe `.cats.one > span` / `.sheet .cats.all > span`: 9/4 padding, ≥ 60 tall (62 with one line);
            // 200 % row tile (`.fs200 .cats.one > span`): 10/12 padding, leading.
            .padding(.vertical, isRow ? 10 : 9)
            .padding(.horizontal, isRow ? Spacing.md : Spacing.xs)
            .frame(maxWidth: .infinity, minHeight: 60, alignment: isRow ? .leading : .top)
            .foregroundStyle(isSelected ? AppColor.onSecondaryContainer : AppColor.onSurfaceVariant)
            .background(isSelected ? AppColor.secondaryContainer : Color.clear, in: shape)
            .overlay { if !isSelected { shape.strokeBorder(AppColor.outlineVariant, lineWidth: 1) } }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(category.label)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview("Category") {
    VStack {
        CategoryQuickRow(selected: .sight, onSelect: { _ in }, onShowAll: {})
        CategoryPickerSheet(selected: .food, allTitle: "Tất cả danh mục", onSelect: { _ in }, onClose: {})
    }
    .padding()
}

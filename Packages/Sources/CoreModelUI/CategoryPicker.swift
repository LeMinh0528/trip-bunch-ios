import CoreModel
import DesignSystem
import SwiftUI

/// "Danh mục — Tất cả ›" + one row of 4 frequent categories; the selected one is moved to the front (FR-EXP-02).
public struct CategoryQuickRow: View {
    private let selected: ExpenseCategory
    private let onSelect: (ExpenseCategory) -> Void
    private let onShowAll: () -> Void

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
            HStack(spacing: Spacing.sm) {
                ForEach(items, id: \.self) { category in
                    // One line in the form row ("Accommod…"); detail screens show the full name.
                    CategoryCell(category: category, isSelected: category == selected, lineLimit: 1) { onSelect(category) }
                }
            }
        }
    }

    private var items: [ExpenseCategory] {
        // The selected category always leads the row (wireframe 05 SCR-011).
        ExpenseCategory.quickRow(selected: selected)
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
/// outline-variant border; selected: secondary-container, no border, filled icon.
private struct CategoryCell: View {
    let category: ExpenseCategory
    let isSelected: Bool
    var lineLimit = 3
    let action: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.md)
        Button(action: action) {
            VStack(spacing: Spacing.xs) {
                Image(systemName: category.symbol)
                    .font(.system(size: ComponentSize.icon))
                    .symbolVariant(isSelected ? .fill : .none)
                    .frame(height: ComponentSize.icon)  // SF Symbols differ in height: keep every tile the same
                // `.cats > span`: 11–12px labels wrapping up to 3 lines (sheet), tiles top-aligned.
                Text(category.label).typeStyle(.labelSmall).lineLimit(lineLimit).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            // wireframe `.cats.one > span` / `.sheet .cats.all > span`: 9/4 padding, ≥ 60 tall (62 with one line).
            .padding(.vertical, 9)
            .padding(.horizontal, Spacing.xs)
            .frame(maxWidth: .infinity, minHeight: 60, alignment: .top)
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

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
                        Image(systemName: Icon.chevronRight).imageScale(.small)
                    }
                    .typeStyle(.label)
                    .foregroundStyle(AppColor.primary)
                }
                .buttonStyle(.plain)
            }
            HStack(spacing: Spacing.sm) {
                ForEach(items, id: \.self) { category in
                    CategoryCell(category: category, isSelected: category == selected) { onSelect(category) }
                }
            }
        }
    }

    private var items: [ExpenseCategory] {
        let frequent = ExpenseCategory.frequent
        return frequent.contains(selected) ? frequent : [selected] + frequent.prefix(3)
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
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 76), spacing: Spacing.sm)], spacing: Spacing.sm) {
                    ForEach(ExpenseCategory.allCases.filter { $0.group == group }, id: \.self) { category in
                        CategoryCell(category: category, isSelected: category == selected) { onSelect(category) }
                    }
                }
            }
        }
    }
}

private struct CategoryCell: View {
    let category: ExpenseCategory
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: Spacing.xs) {
                Image(systemName: category.symbol).font(.system(size: 18, weight: .medium))
                Text(category.label).typeStyle(.micro).lineLimit(2).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, minHeight: 64)
            .padding(.horizontal, Spacing.xs)
            .foregroundStyle(isSelected ? AppColor.onPrimary : AppColor.onPrimaryContainer)
            .background(isSelected ? AppColor.primary : AppColor.surface, in: RoundedRectangle(cornerRadius: Radius.md))
            .overlay { if !isSelected { RoundedRectangle(cornerRadius: Radius.md).stroke(AppColor.outline, lineWidth: 1) } }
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

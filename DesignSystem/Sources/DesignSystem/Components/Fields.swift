import SwiftUI
import UIKit

/// Label of a group of controls outside a field box (Label Large, on-surface) with an optional trailing hint.
public struct FieldLabel<Trailing: View>: View {
    private let text: String
    private let trailing: Trailing

    public init(_ text: String, @ViewBuilder trailing: () -> Trailing = { EmptyView() }) {
        self.text = text
        self.trailing = trailing()
    }

    public var body: some View {
        HStack {
            Text(text).typeStyle(.labelLarge).foregroundStyle(AppColor.onSurface)
            Spacer()
            trailing
        }
        .padding(.top, Spacing.sm)
    }
}

/// Error sentence under a field (E1): Body Small, error.
public struct FieldError: View {
    private let text: String
    public init(_ text: String) { self.text = text }
    public var body: some View {
        Text(text).typeStyle(.bodySmall).foregroundStyle(AppColor.error)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Spacing.lg)
            .accessibilityAddTraits(.updatesFrequently)
    }
}

/// "ⓘ hint … 6 / 100" line under a field.
public struct HelpText: View {
    private let text: String
    private let counter: String?

    public init(_ text: String, counter: String? = nil) {
        self.text = text
        self.counter = counter
    }

    public var body: some View {
        HStack(alignment: .top, spacing: Spacing.xs) {
            if !text.isEmpty { Image(systemName: Icon.info).font(.system(size: ComponentSize.iconMeta)) }
            Text(text).frame(maxWidth: .infinity, alignment: .leading)
            if let counter { Text(counter) }
        }
        .typeStyle(.bodySmall)
        .foregroundStyle(AppColor.onSurfaceVariant)
        .padding(.horizontal, Spacing.lg)
    }
}

/// TripBunch field box (DESIGN "Inputs"; not M3 outlined): white, 1pt outline-variant, 16pt corners.
/// Focus: 2pt primary. Error: 2pt error over error-container 35 % on white.
struct FieldChrome: ViewModifier {
    let isFocused: Bool
    let hasError: Bool
    var minHeight: CGFloat = TouchTarget.minimum
    /// 12 for two fields side by side (wireframe `.row > .grow > .field`).
    var horizontalPadding: CGFloat = Spacing.lg

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Radius.lg)
        content
            .padding(.horizontal, horizontalPadding)
            .frame(minHeight: minHeight)
            .background {
                shape.fill(AppColor.card)
                    .overlay { if hasError { shape.fill(AppColor.fieldErrorFill) } }
            }
            .overlay {
                shape.strokeBorder(
                    hasError ? AppColor.error : (isFocused ? AppColor.primary : AppColor.outlineVariant),
                    lineWidth: hasError || isFocused ? 2 : 1
                )
            }
    }
}

/// Label inside the box, top-left (Label Medium): on-surface-variant, primary on focus, error on error.
struct InnerLabel: View {
    let text: String
    let isFocused: Bool
    let hasError: Bool

    var body: some View {
        Text(text)
            .typeStyle(.labelMedium)
            .foregroundStyle(hasError ? AppColor.error : (isFocused ? AppColor.primary : AppColor.onSurfaceVariant))
            .lineLimit(1)
    }
}

/// Single-line text field: label inside the box, value in Body Large, error, helper, counter and clear button.
public struct FormField: View {
    private let label: String?
    private let placeholder: String
    @Binding private var text: String
    private let error: String?
    private let help: String?
    private let maxLength: Int?
    private let leadingIcon: String?
    private let keyboard: UIKeyboardType
    private let onFocusLost: (() -> Void)?
    @FocusState private var isFocused: Bool

    public init(
        _ label: String?, placeholder: String = "", text: Binding<String>, error: String? = nil, help: String? = nil,
        maxLength: Int? = nil, leadingIcon: String? = nil, keyboard: UIKeyboardType = .default,
        onFocusLost: (() -> Void)? = nil
    ) {
        self.label = label
        self.placeholder = placeholder
        _text = text
        self.error = error
        self.help = help
        self.maxLength = maxLength
        self.leadingIcon = leadingIcon
        self.keyboard = keyboard
        self.onFocusLost = onFocusLost
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            HStack(spacing: Spacing.md) {
                if let leadingIcon {
                    Image(systemName: leadingIcon).font(.system(size: ComponentSize.icon)).foregroundStyle(AppColor.onSurfaceVariant)
                }
                VStack(alignment: .leading, spacing: 2) {
                    if let label { InnerLabel(text: label, isFocused: isFocused, hasError: error != nil) }
                    TextField(placeholder, text: $text)
                        .typeStyle(.bodyLarge)
                        .foregroundStyle(AppColor.onSurface)
                        .tint(AppColor.primary)
                        .keyboardType(keyboard)
                        .focused($isFocused)
                        .onChange(of: isFocused) { if !$0 { onFocusLost?() } }
                        .accessibilityLabel(label ?? placeholder)
                }
                .padding(.vertical, Spacing.sm)
                if isFocused && !text.isEmpty {
                    Button { text = "" } label: {
                        Image(systemName: Icon.clear).foregroundStyle(AppColor.onSurfaceVariant)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(tr("action_clear"))
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { isFocused = true }
            .modifier(FieldChrome(isFocused: isFocused, hasError: error != nil, minHeight: label == nil ? ComponentSize.fieldNoLabel : ComponentSize.field))
            if let error { FieldError(error) }
            // The "{n} / max" counter rides on the help line only (SRS SCR-004: Điểm đến; SCR-024: tên hiển thị).
            if let help {
                HelpText(help, counter: maxLength.map { tr("common_counter", ["count": String(text.count), "max": String($0)]) })
            }
        }
    }
}

/// Multi-line field with counter (Lời nhắn, Ghi chú); label inside the box.
public struct TextAreaField: View {
    private let label: String?
    private let placeholder: String
    @Binding private var text: String
    private let maxLength: Int?
    private let showsCounter: Bool
    private let error: String?
    @FocusState private var isFocused: Bool

    /// `showsCounter`: "{n} / max" inside the box, bottom-right (SCR-004 Lời nhắn only; other notes have none in the wireframes).
    public init(
        _ label: String?, placeholder: String, text: Binding<String>, maxLength: Int? = nil, showsCounter: Bool = false,
        error: String? = nil
    ) {
        self.label = label
        self.placeholder = placeholder
        _text = text
        self.maxLength = maxLength
        self.showsCounter = showsCounter
        self.error = error
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            VStack(alignment: .leading, spacing: 2) {
                if let label { InnerLabel(text: label, isFocused: isFocused, hasError: error != nil) }
                TextField(placeholder, text: $text, axis: .vertical)
                    .lineLimit(3...8)
                    .typeStyle(.bodyLarge)
                    .tint(AppColor.primary)
                    .focused($isFocused)
                    .accessibilityLabel(label ?? placeholder)
                // Counter inside the box, bottom-right (wireframe 03 Lời nhắn, 2026-12-13).
                if showsCounter, let maxLength {
                    Text(tr("common_counter", ["count": String(text.count), "max": String(maxLength)]))
                        .typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .padding(.top, Spacing.xs)
                }
            }
            .padding(.vertical, Spacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .modifier(FieldChrome(isFocused: isFocused, hasError: error != nil))
            if let error { FieldError(error) }
        }
    }
}

/// Amount entry + currency box ("25.00 | USD ▾"). Text stays raw; the ViewModel parses it with
/// `Currency.minorUnits(from:currency:)` so no Double ever touches the amount.
public struct AmountField: View {
    private let label: String?
    @Binding private var text: String
    private let currencyCode: String
    private let error: String?
    private let onCurrencyTap: (() -> Void)?
    @FocusState private var isFocused: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(
        _ label: String?, text: Binding<String>, currencyCode: String, error: String? = nil,
        onCurrencyTap: (() -> Void)? = nil
    ) {
        self.label = label
        _text = text
        self.currencyCode = currencyCode
        self.error = error
        self.onCurrencyTap = onCurrencyTap
    }

    public var body: some View {
        // Large text (DESIGN "Cỡ chữ lớn 200%"): amount and currency stack instead of sharing the row.
        let row = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.sm)) : AnyLayout(HStackLayout(spacing: Spacing.sm))
        VStack(alignment: .leading, spacing: Spacing.xs) {
            row {
                VStack(alignment: .leading, spacing: 2) {
                    if let label { InnerLabel(text: label, isFocused: isFocused, hasError: error != nil) }
                    // wireframe SCR-011 "Số tiền": 24px regular tabular figures.
                    TextField("0", text: $text)
                        .font(TypeStyle.headlineSmall.font(size: 24))
                        .monospacedDigit()
                        .tint(AppColor.primary)
                        .keyboardType(.decimalPad)
                        .focused($isFocused)
                        .accessibilityLabel(label ?? currencyCode)
                }
                .padding(.vertical, Spacing.sm)
                .frame(maxWidth: .infinity, alignment: .leading)
                .modifier(FieldChrome(isFocused: isFocused, hasError: error != nil, minHeight: ComponentSize.field))
                Button { onCurrencyTap?() } label: {
                    HStack(spacing: Spacing.xs) {
                        Text(currencyCode).typeStyle(.bodyLarge)  // `.field` 16px
                        if onCurrencyTap != nil { Image(systemName: Icon.chevronDown).font(.system(size: ComponentSize.iconChip)) }
                    }
                    .foregroundStyle(AppColor.onSurface)
                    .modifier(FieldChrome(isFocused: false, hasError: false, minHeight: ComponentSize.fieldNoLabel))
                }
                .buttonStyle(.plain)
                .disabled(onCurrencyTap == nil)
            }
            if let error { FieldError(error) }
        }
    }
}

/// Read-only field that opens a picker (currency, date, timezone): label inside, value, trailing chevron or lock.
public struct SelectField: View {
    private let label: String?
    private let value: String
    private let leadingIcon: String?
    private let isLocked: Bool
    private let isCompact: Bool
    private let isPlaceholder: Bool
    private let action: () -> Void

    /// `isCompact`: half-width field beside another (dates of SCR-004): 12pt sides, label over "icon value" in
    /// Body Medium, no chevron. `isPlaceholder`: `value` is the empty text ("Chưa chọn"), drawn on-surface-variant.
    public init(
        _ label: String?, value: String, leadingIcon: String? = nil, isLocked: Bool = false, isCompact: Bool = false,
        isPlaceholder: Bool = false, action: @escaping () -> Void
    ) {
        self.label = label
        self.value = value
        self.leadingIcon = leadingIcon
        self.isLocked = isLocked
        self.isCompact = isCompact
        self.isPlaceholder = isPlaceholder
        self.action = action
    }

    private var valueColor: Color { isPlaceholder ? AppColor.onSurfaceVariant : AppColor.onSurface }

    public var body: some View {
        if isCompact { compact } else { regular }
    }

    private var compact: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                if let label { InnerLabel(text: label, isFocused: false, hasError: false) }
                HStack(spacing: Spacing.sm) {
                    if let leadingIcon {
                        Image(systemName: leadingIcon).font(.system(size: ComponentSize.iconSmall)).foregroundStyle(AppColor.onSurfaceVariant)
                    }
                    Text(value).typeStyle(.bodyMedium).foregroundStyle(valueColor).lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, Spacing.sm)
            .modifier(FieldChrome(isFocused: false, hasError: false, minHeight: ComponentSize.field, horizontalPadding: Spacing.md))
        }
        .buttonStyle(.plain)
        .disabled(isLocked)
        .accessibilityLabel(label.map { "\($0), \(value)" } ?? value)
    }

    private var regular: some View {
        Button(action: action) {
            HStack(spacing: Spacing.md) {
                if let leadingIcon {
                    Image(systemName: leadingIcon).font(.system(size: ComponentSize.icon)).foregroundStyle(AppColor.onSurfaceVariant)
                }
                VStack(alignment: .leading, spacing: 2) {
                    if let label { InnerLabel(text: label, isFocused: false, hasError: false) }
                    Text(value).typeStyle(.bodyLarge).foregroundStyle(valueColor).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, Spacing.sm)
                Image(systemName: isLocked ? Icon.lock : Icon.chevronDown)
                    .font(.system(size: ComponentSize.iconSmall))
                    .foregroundStyle(AppColor.onSurfaceVariant)
            }
            .modifier(FieldChrome(isFocused: false, hasError: false, minHeight: label == nil ? ComponentSize.fieldNoLabel : ComponentSize.field))
        }
        .buttonStyle(.plain)
        .disabled(isLocked)
        .accessibilityLabel(label.map { "\($0), \(value)" } ?? value)
    }
}

/// Search box of picker sheets: white field box, leading search icon, no label.
public struct SearchField: View {
    private let placeholder: String
    @Binding private var text: String
    @FocusState private var isFocused: Bool

    public init(_ placeholder: String, text: Binding<String>) {
        self.placeholder = placeholder
        _text = text
    }

    public var body: some View {
        HStack(spacing: Spacing.md) {
            Image(systemName: Icon.search).font(.system(size: ComponentSize.icon)).foregroundStyle(AppColor.onSurfaceVariant)
            TextField(placeholder, text: $text).typeStyle(.bodyLarge).tint(AppColor.primary).focused($isFocused).autocorrectionDisabled()
        }
        .modifier(FieldChrome(isFocused: isFocused, hasError: false, minHeight: ComponentSize.fieldNoLabel))
    }
}

#Preview("Fields") {
    ScrollView {
        VStack(spacing: Spacing.md) {
            FormField("Tiêu đề", placeholder: "Đà Lạt cuối tuần", text: .constant("Đà Lạt"), maxLength: 100)
            FormField("Tên", text: .constant("Lan"), error: "Tên này đã có trong nhóm")
            TextAreaField("Lời nhắn", placeholder: "Đi đâu, điểm hẹn…", text: .constant(""), maxLength: 2000)
            AmountField("Số tiền", text: .constant("25.00"), currencyCode: "USD") {}
            SelectField("Tiền tệ chính", value: "VND · Đồng Việt Nam") {}
            SelectField("Tiền tệ chính", value: "VND · Đồng Việt Nam", isLocked: true) {}
            SearchField("Tìm theo mã hoặc tên", text: .constant(""))
        }
        .padding()
    }
    .background(AppColor.contentTray)
}

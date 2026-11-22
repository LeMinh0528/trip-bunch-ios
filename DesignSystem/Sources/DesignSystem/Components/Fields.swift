import SwiftUI
import UIKit

/// Label above a field (13/600 ink) with an optional trailing hint ("Tuỳ chọn", "Tất cả ›").
public struct FieldLabel<Trailing: View>: View {
    private let text: String
    private let trailing: Trailing

    public init(_ text: String, @ViewBuilder trailing: () -> Trailing = { EmptyView() }) {
        self.text = text
        self.trailing = trailing()
    }

    public var body: some View {
        HStack {
            Text(text).typeStyle(.label).foregroundStyle(AppColor.onSurface)
            Spacer()
            trailing
        }
        .padding(.top, Spacing.sm)
    }
}

/// Red message under a field (E1).
public struct FieldError: View {
    private let text: String
    public init(_ text: String) { self.text = text }
    public var body: some View {
        Text(text).typeStyle(.caption).foregroundStyle(AppColor.negative)
            .frame(maxWidth: .infinity, alignment: .leading)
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
            Image(systemName: Icon.info).imageScale(.small)
            Text(text).frame(maxWidth: .infinity, alignment: .leading)
            if let counter { Text(counter) }
        }
        .typeStyle(.caption)
        .foregroundStyle(AppColor.onSurfaceMuted)
    }
}

/// Field chrome (DESIGN "Inputs"): white, hairline, 12pt radius; teal border + mist halo on focus;
/// red border + red-soft fill on error.
struct FieldChrome: ViewModifier {
    let isFocused: Bool
    let hasError: Bool

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, Spacing.md)
            .frame(minHeight: TouchTarget.minimum)
            .background(hasError ? AppColor.negativeContainer : AppColor.surface, in: RoundedRectangle(cornerRadius: Radius.md))
            .overlay {
                RoundedRectangle(cornerRadius: Radius.md)
                    .stroke(hasError ? AppColor.negative : (isFocused ? AppColor.primary : AppColor.outline), lineWidth: 1)
            }
            .background {
                if isFocused && !hasError {
                    RoundedRectangle(cornerRadius: Radius.md + 3).stroke(AppColor.primaryContainer, lineWidth: 3).padding(-3)
                }
            }
    }
}

/// Single-line text field with label, error, helper, counter and clear button.
public struct FormField: View {
    private let label: String?
    private let placeholder: String
    @Binding private var text: String
    private let error: String?
    private let help: String?
    private let maxLength: Int?
    private let leadingIcon: String?
    private let keyboard: UIKeyboardType
    @FocusState private var isFocused: Bool

    public init(
        _ label: String?, placeholder: String = "", text: Binding<String>, error: String? = nil, help: String? = nil,
        maxLength: Int? = nil, leadingIcon: String? = nil, keyboard: UIKeyboardType = .default
    ) {
        self.label = label
        self.placeholder = placeholder
        _text = text
        self.error = error
        self.help = help
        self.maxLength = maxLength
        self.leadingIcon = leadingIcon
        self.keyboard = keyboard
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            if let label { FieldLabel(label) }
            HStack(spacing: Spacing.sm) {
                if let leadingIcon { Image(systemName: leadingIcon).foregroundStyle(AppColor.onSurfaceMuted) }
                TextField(placeholder, text: $text)
                    .typeStyle(.body)
                    .keyboardType(keyboard)
                    .focused($isFocused)
                    .accessibilityLabel(label ?? placeholder)
                if isFocused && !text.isEmpty {
                    Button { text = "" } label: {
                        Image(systemName: Icon.clear).foregroundStyle(AppColor.onSurfaceMuted)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(tr("action_clear"))
                }
            }
            .modifier(FieldChrome(isFocused: isFocused, hasError: error != nil))
            if let error { FieldError(error) }
            if help != nil || maxLength != nil {
                HelpText(help ?? "", counter: maxLength.map { tr("common_counter", ["count": String(text.count), "max": String($0)]) })
            }
        }
    }
}

/// Multi-line field with counter (Lời nhắn, Ghi chú).
public struct TextAreaField: View {
    private let label: String?
    private let placeholder: String
    @Binding private var text: String
    private let maxLength: Int?
    private let error: String?
    @FocusState private var isFocused: Bool

    public init(_ label: String?, placeholder: String, text: Binding<String>, maxLength: Int? = nil, error: String? = nil) {
        self.label = label
        self.placeholder = placeholder
        _text = text
        self.maxLength = maxLength
        self.error = error
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            if let label { FieldLabel(label) }
            TextField(placeholder, text: $text, axis: .vertical)
                .lineLimit(3...8)
                .typeStyle(.body)
                .focused($isFocused)
                .padding(.vertical, Spacing.md)
                .modifier(FieldChrome(isFocused: isFocused, hasError: error != nil))
                .accessibilityLabel(label ?? placeholder)
            if let error { FieldError(error) }
            if let maxLength {
                Text(tr("common_counter", ["count": String(text.count), "max": String(maxLength)]))
                    .typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
    }
}

/// Amount entry + currency button ("25.00 | USD ▾"). Text stays raw; the ViewModel parses it with
/// `Currency.minorUnits(from:currency:)` so no Double ever touches the amount.
public struct AmountField: View {
    private let label: String?
    @Binding private var text: String
    private let currencyCode: String
    private let error: String?
    private let onCurrencyTap: (() -> Void)?
    @FocusState private var isFocused: Bool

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
        VStack(alignment: .leading, spacing: Spacing.xs) {
            if let label { FieldLabel(label) }
            HStack(spacing: Spacing.sm) {
                TextField("0", text: $text)
                    .typeStyle(.title)
                    .keyboardType(.decimalPad)
                    .focused($isFocused)
                    .modifier(FieldChrome(isFocused: isFocused, hasError: error != nil))
                    .accessibilityLabel(label ?? currencyCode)
                Button { onCurrencyTap?() } label: {
                    HStack(spacing: Spacing.xs) {
                        Text(currencyCode).typeStyle(.bodyStrong)
                        if onCurrencyTap != nil { Image(systemName: Icon.chevronDown).imageScale(.small) }
                    }
                    .foregroundStyle(AppColor.onSurface)
                    .modifier(FieldChrome(isFocused: false, hasError: false))
                }
                .buttonStyle(.plain)
                .disabled(onCurrencyTap == nil)
            }
            if let error { FieldError(error) }
        }
    }
}

/// Read-only field that opens a picker (currency, date, timezone): value + chevron.
public struct SelectField: View {
    private let label: String?
    private let value: String
    private let leadingIcon: String?
    private let isLocked: Bool
    private let action: () -> Void

    public init(_ label: String?, value: String, leadingIcon: String? = nil, isLocked: Bool = false, action: @escaping () -> Void) {
        self.label = label
        self.value = value
        self.leadingIcon = leadingIcon
        self.isLocked = isLocked
        self.action = action
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            if let label { FieldLabel(label) }
            Button(action: action) {
                HStack(spacing: Spacing.sm) {
                    if let leadingIcon { Image(systemName: leadingIcon).foregroundStyle(AppColor.onSurfaceMuted) }
                    Text(value).typeStyle(.body).foregroundStyle(AppColor.onSurface).frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: isLocked ? Icon.lock : Icon.chevronDown).imageScale(.small).foregroundStyle(AppColor.onSurfaceMuted)
                }
                .modifier(FieldChrome(isFocused: false, hasError: false))
            }
            .buttonStyle(.plain)
            .disabled(isLocked)
            .accessibilityLabel(label.map { "\($0), \(value)" } ?? value)
        }
    }
}

/// Search box of picker sheets.
public struct SearchField: View {
    private let placeholder: String
    @Binding private var text: String
    @FocusState private var isFocused: Bool

    public init(_ placeholder: String, text: Binding<String>) {
        self.placeholder = placeholder
        _text = text
    }

    public var body: some View {
        HStack(spacing: Spacing.sm) {
            Image(systemName: Icon.search).foregroundStyle(AppColor.onSurfaceMuted)
            TextField(placeholder, text: $text).typeStyle(.body).focused($isFocused).autocorrectionDisabled()
        }
        .modifier(FieldChrome(isFocused: isFocused, hasError: false))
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
    .background(AppColor.background)
}

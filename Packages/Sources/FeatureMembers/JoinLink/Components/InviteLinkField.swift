import DesignSystem
import SwiftUI

/// Link field of "Tham gia bằng link": link icon, text, system PasteButton when empty (no paste prompt on iOS 16),
/// clear button when filled, green check when valid, red border + message when invalid.
struct InviteLinkField: View {
    let text: String
    let isValid: Bool
    let showsError: Bool
    let onChange: (String) -> Void
    let onPaste: (String) -> Void
    let onFocusLost: () -> Void
    let onClear: () -> Void
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            HStack(spacing: Spacing.sm) {
                Image(systemName: Icon.link).font(.system(size: ComponentSize.icon)).foregroundStyle(AppColor.onSurfaceVariant)
                TextField(tr("jsc_link_placeholder"), text: Binding(get: { text }, set: { onChange($0) }))
                    .typeStyle(.bodyLarge)
                    .tint(AppColor.primary)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($isFocused)
                    .accessibilityLabel(tr("jsc_link_field_label"))
                if isValid {
                    Image(systemName: Icon.checkCircle).foregroundStyle(AppColor.success)
                        .accessibilityLabel(tr("jsc_link_valid"))
                }
                if text.isEmpty {
                    PasteButton(payloadType: String.self) { strings in
                        onPaste(strings.first ?? "")
                    }
                    .buttonBorderShape(.capsule)
                    .labelStyle(.titleAndIcon)
                    .tint(AppColor.primary)
                } else {
                    Button(action: onClear) {
                        Image(systemName: Icon.clear).foregroundStyle(AppColor.onSurfaceVariant)
                            .frame(minWidth: TouchTarget.minimum, minHeight: TouchTarget.minimum)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(tr("jsc_link_clear"))
                }
            }
            // TripBunch field box (DESIGN "Inputs"): white, 16pt corners; focus 2pt primary, error 2pt error on error tint.
            .padding(.horizontal, Spacing.lg)
            .frame(minHeight: 52)
            .background {
                RoundedRectangle(cornerRadius: Radius.lg).fill(AppColor.card)
                    .overlay { if showsError { RoundedRectangle(cornerRadius: Radius.lg).fill(AppColor.fieldErrorFill) } }
            }
            .overlay {
                RoundedRectangle(cornerRadius: Radius.lg)
                    .strokeBorder(showsError ? AppColor.error : (isFocused ? AppColor.primary : AppColor.outlineVariant),
                                  lineWidth: showsError || isFocused ? 2 : 1)
            }
            .onChange(of: isFocused) { focused in if !focused { onFocusLost() } }
            if showsError { FieldError(tr("jsc_paste_invalid")) }
        }
    }
}

#Preview {
    VStack(spacing: Spacing.lg) {
        InviteLinkField(text: "", isValid: false, showsError: false, onChange: { _ in }, onPaste: { _ in }, onFocusLost: {}, onClear: {})
        InviteLinkField(text: "tripbunchapp.com/i/k3P9xQ2mZ7vT1bW4nR8yLq", isValid: true, showsError: false,
                        onChange: { _ in }, onPaste: { _ in }, onFocusLost: {}, onClear: {})
        InviteLinkField(text: "facebook.com/groups/dalat", isValid: false, showsError: true,
                        onChange: { _ in }, onPaste: { _ in }, onFocusLost: {}, onClear: {})
    }
    .padding()
    .background(AppColor.contentTray)
}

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
                Image(systemName: Icon.link).foregroundStyle(AppColor.onSurfaceMuted)
                TextField(tr("jsc_link_placeholder"), text: Binding(get: { text }, set: { onChange($0) }))
                    .typeStyle(.body)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($isFocused)
                    .accessibilityLabel(tr("jsc_link_field_label"))
                if isValid {
                    Image(systemName: Icon.checkCircle).foregroundStyle(AppColor.positive)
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
                        Image(systemName: Icon.clear).foregroundStyle(AppColor.onSurfaceMuted)
                            .frame(minWidth: TouchTarget.minimum, minHeight: TouchTarget.minimum)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(tr("jsc_link_clear"))
                }
            }
            .padding(.horizontal, Spacing.md)
            .frame(minHeight: TouchTarget.minimum)
            .background(showsError ? AppColor.negativeContainer : AppColor.surface, in: RoundedRectangle(cornerRadius: Radius.md))
            .overlay {
                RoundedRectangle(cornerRadius: Radius.md)
                    .stroke(showsError ? AppColor.negative : (isFocused ? AppColor.primary : AppColor.outline), lineWidth: 1)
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
    .background(AppColor.background)
}

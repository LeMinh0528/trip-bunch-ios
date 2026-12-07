import CoreModel
import DesignSystem
import SwiftUI
import UserDomain

extension View {
    /// GuestReset dialog over every screen (error-states §4.1, SRS-ERR-FR-08); the App puts it on the signed-in root.
    /// The 90-day cleanup deleted this device's guest; "Đăng nhập" / "Đã hiểu" → `onGuestReset(signIn)`.
    /// (An expired Google session is not a dialog: the App shows the normal signed-out SCR-002 root.)
    public func sessionAlerts(
        auth: any AuthRepository, onGuestReset: @escaping @MainActor (_ signIn: Bool) -> Void
    ) -> some View {
        modifier(SessionAlerts(auth: auth, onGuestReset: onGuestReset))
    }
}

private struct SessionAlerts: ViewModifier {
    let auth: any AuthRepository
    let onGuestReset: @MainActor (Bool) -> Void

    @State private var guestReset = false

    func body(content: Content) -> some View {
        // Buttons never close it, only the alert going away does.
        content
            .tripDialog(isPresented: Binding(get: { guestReset }, set: { _ in })) {
                TripDialog(
                    icon: Icon.info, title: tr("err_guest_session_title"), message: tr("err_guest_session_body"),
                    primary: .init(tr("err_guest_session_cta")) {
                        auth.dismissGuestReset()
                        onGuestReset(true)
                    },
                    cancel: .init(tr("action_ok")) {
                        auth.dismissGuestReset()
                        onGuestReset(false)
                    },
                    dismissesOnScrim: false
                )
            }
            .task { for await next in auth.observeSessionAlert() { guestReset = next == .guestReset } }
    }
}

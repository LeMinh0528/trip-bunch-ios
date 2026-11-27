import SwiftUI

/// App icon artwork (docs/design-system/app-icon.png) for welcome, sign-in and update screens.
public struct AppLogo: View {
    private let size: CGFloat
    public init(size: CGFloat = 88) { self.size = size }
    public var body: some View {
        Image("AppLogo", bundle: .module)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.2237, style: .continuous))
            .elevation(.appIcon, cornerRadius: size * 0.2237)
            .accessibilityHidden(true)
    }
}

#Preview { AppLogo() }

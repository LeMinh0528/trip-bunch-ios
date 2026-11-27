import DesignSystem
import SwiftUI

// Shared pieces of the onboarding world (SCR-001 welcome + SCR-002), tokens.json `color.onboarding` / `assets.onboarding`.

enum OnboardingMetrics {
    /// `assets.onboarding.spacing.contentX`.
    static let contentX: CGFloat = 24
    /// Pages 2 / 3 and the invite page: image width = 112% of the screen (transparent sides spill off-screen).
    static let insetScale: CGFloat = 1.12
    /// Pulled up under the logo / trimmed off the transparent bottom of the inset images.
    static let insetPullUp: CGFloat = 34
    static let insetTrimBottom: CGFloat = 24
    /// SCR-002 hero crop 616:644 (width : height), anchored to the top.
    static let heroRatio: CGFloat = 616.0 / 644.0
}

/// Text in the onboarding type scale: a TypeStyle face at a custom size / line height, scaled with Dynamic Type.
struct OnboardingText: ViewModifier {
    let face: TypeStyle
    let lineHeight: CGFloat
    let tracking: CGFloat
    @ScaledMetric private var size: CGFloat

    init(face: TypeStyle, size: CGFloat, lineHeight: CGFloat, tracking: CGFloat = 0, relativeTo: Font.TextStyle) {
        self.face = face
        self.lineHeight = lineHeight
        self.tracking = tracking
        _size = ScaledMetric(wrappedValue: size, relativeTo: relativeTo)
    }

    func body(content: Content) -> some View {
        content.font(face.font(size: size)).tracking(tracking).lineSpacing(max(0, lineHeight - size) / 2)
    }
}

extension View {
    /// Title 32/36 700 −0.02em (`assets.onboarding.typography.title`); the invite page uses 28/34.
    func onboardingTitle(size: CGFloat = 32, lineHeight: CGFloat = 36) -> some View {
        modifier(OnboardingText(face: .displaySmall, size: size, lineHeight: lineHeight, tracking: -0.02 * size, relativeTo: .largeTitle))
            .foregroundStyle(AppColor.onOnboarding)
            .accessibilityAddTraits(.isHeader)
    }

    /// Body 15/22, ink at 78%.
    func onboardingBody() -> some View {
        modifier(OnboardingText(face: .bodyLarge, size: 15, lineHeight: 22, relativeTo: .body))
            .foregroundStyle(AppColor.onOnboarding.opacity(0.78))
    }
}

/// Logo: app mark 26×19 + "TripBunch" 18/700; decorative. White on a photo, ink on the cream background.
struct OnboardingLogo: View {
    let onPhoto: Bool

    var body: some View {
        HStack(spacing: 7) {
            Image(onPhoto ? "OnboardingMarkColor" : "OnboardingMarkDuo", bundle: .module)
                .resizable()
                .frame(width: 26, height: 19)
            Text(tr("app_name"))
                .font(TypeStyle.displaySmall.font(size: 18))
                .tracking(-0.18)
                .foregroundStyle(onPhoto ? Color.white : AppColor.onOnboarding)
        }
        .accessibilityHidden(true)
    }
}

/// Inset artwork of pages 2 / 3 and the invite page; `width` = screen width.
struct OnboardingInsetImage: View {
    let name: String
    let width: CGFloat

    var body: some View {
        Image(name, bundle: .module)
            .resizable()
            .scaledToFit()
            .frame(width: width * OnboardingMetrics.insetScale)
            .frame(width: width)
            .padding(.top, -OnboardingMetrics.insetPullUp)
            .padding(.bottom, -OnboardingMetrics.insetTrimBottom)
            .accessibilityHidden(true)
    }
}

/// Page dots: 8pt, the current one 24pt wide in primary; read as "Trang n / total".
struct PageDots: View {
    let page: Int
    let count: Int

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<count, id: \.self) { index in
                Capsule()
                    .fill(index == page ? AppColor.primary : AppColor.onOnboarding.opacity(0.22))
                    .frame(width: index == page ? 24 : 8, height: 8)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(tr("onb_page_a11y", ["n": "\(page + 1)", "total": "\(count)"]))
    }
}

/// Footer without bar or divider: 16 sides, 12 top, 18 bottom above the home indicator; 56pt buttons.
struct OnboardingFooter<Content: View>: View {
    var spacing: CGFloat = 2
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: spacing) { content }
            .environment(\.buttonSize, .medium)
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 18)
    }
}

/// Text button under the main CTA: 48pt, title-medium; ink ("Bỏ qua") or primary ("Dùng thử…").
struct OnboardingTextButton: View {
    let title: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title).typeStyle(.titleMedium).lineLimit(1)
                .frame(maxWidth: .infinity, minHeight: 48)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(color)
    }
}

/// SCR-002 hero bottom edge: wave (SVG 100×100 `M0 0H100V78C80 74 62 80 44 90S12 101 0 99Z`, stretched).
struct WaveBottomShape: Shape {
    func path(in rect: CGRect) -> Path {
        let x = rect.width / 100
        let y = rect.height / 100
        var path = Path()
        path.move(to: .zero)
        path.addLine(to: CGPoint(x: 100 * x, y: 0))
        path.addLine(to: CGPoint(x: 100 * x, y: 78 * y))
        path.addCurve(to: CGPoint(x: 44 * x, y: 90 * y), control1: CGPoint(x: 80 * x, y: 74 * y), control2: CGPoint(x: 62 * x, y: 80 * y))
        path.addCurve(to: CGPoint(x: 0, y: 99 * y), control1: CGPoint(x: 26 * x, y: 100 * y), control2: CGPoint(x: 12 * x, y: 101 * y))
        path.closeSubpath()
        return path
    }
}

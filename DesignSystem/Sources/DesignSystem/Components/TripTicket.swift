import SwiftUI

/// One half of the ticket stub: a figure and its label.
public struct TicketStub: Sendable {
    public let value: String
    public let label: String

    public init(value: String, label: String) {
        self.value = value
        self.label = label
    }
}

/// "Chuyến đã đi" boarding-pass ticket (DESIGN signature, SCR-026): 20pt corners, 118° wash
/// (primary-container × secondary-container → secondary-container → success-container 38 %), card shadow.
/// Main part: 48pt primary circle with a plane, the 36/40 700 count, a one-line label, optional trailing accessory
/// (favourite mark). Stub: two halves (22/700 figure + 13pt text) split by a faint rule, under a dashed perforation
/// with two 22pt notches in the tray colour.
public struct TripTicket<Accessory: View>: View {
    private let count: String
    private let label: String
    private let stubs: (TicketStub, TicketStub)
    private let accessory: Accessory

    public init(count: String, label: String, stubs: (TicketStub, TicketStub), @ViewBuilder accessory: () -> Accessory = { EmptyView() }) {
        self.count = count
        self.label = label
        self.stubs = stubs
        self.accessory = accessory()
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: Tokens.Component.Ticket.mainGap) {
                Image(systemName: Icon.plane)
                    .font(.system(size: Tokens.Component.Ticket.discIcon, weight: .medium))
                    .foregroundStyle(AppColor.onPrimary)
                    .frame(width: Tokens.Component.Ticket.disc, height: Tokens.Component.Ticket.disc)
                    .background(AppColor.primary, in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    Text(count).typeStyle(.displaySmall).foregroundStyle(AppColor.onSurface).lineLimit(1)
                    Text(label).typeStyle(.bodyMedium).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.top, Spacing.lg)
            .padding(.bottom, Tokens.Component.Ticket.mainBottom)
            .overlay(alignment: .topTrailing) { accessory.padding(Spacing.lg) }
            Perforation()
            HStack(spacing: 0) {
                stub(stubs.0)
                Rectangle().fill(AppColor.onSecondaryContainer.opacity(Tokens.Component.Ticket.dividerAlpha)).frame(width: 1)
                    .padding(.trailing, Tokens.Component.Ticket.stubGap)
                stub(stubs.1)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Spacing.lg)
            .padding(.top, Spacing.md)
            .padding(.bottom, Tokens.Component.Ticket.stubBottom)
        }
        .foregroundStyle(AppColor.onSecondaryContainer)
        .background {
            LinearGradient(stops: [
                .init(color: AppColor.primaryContainer.opacity(Tokens.Component.Ticket.startMix), location: 0),
                .init(color: AppColor.secondaryContainer, location: Tokens.Component.Ticket.mid),
                .init(color: AppColor.successContainer.opacity(Tokens.Component.Ticket.endMix), location: 1),
            ], startPoint: UnitPoint(x: 0, y: 0.2), endPoint: UnitPoint(x: 1, y: 0.8))
            .background(AppColor.secondaryContainer)
        }
        // Dark: a white 6 % highlight on the top edge (DESIGN "Giao diện tối").
        .overlay(alignment: .top) {
            Rectangle().fill(AppColor.dynamic(0xFFFFFF, 0xFFFFFF, lightAlpha: 0, darkAlpha: 0.06)).frame(height: 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: Tokens.Component.Ticket.radius))
        .panelShadow(cornerRadius: Tokens.Component.Ticket.radius)
        .accessibilityElement(children: .combine)
    }

    private func stub(_ stub: TicketStub) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(stub.value).font(TypeStyle.figureLarge.font(size: 22)).monospacedDigit().foregroundStyle(AppColor.onSurface)
                .lineLimit(1).minimumScaleFactor(0.7)
            Text(stub.label).font(TypeStyle.bodyMedium.font(size: Tokens.Component.Ticket.statLabel + 1)).lineLimit(1)  // tokens 0.5.1: text ≤16 +1
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Dashed 2pt line (10pt rhythm) with a 22pt notch in the tray colour at each edge.
private struct Perforation: View {
    var body: some View {
        ZStack {
            Line().stroke(AppColor.onSecondaryContainer.opacity(0.35), style: StrokeStyle(lineWidth: 2, dash: [5, 5]))
                .frame(height: 2)
            HStack {
                Circle().fill(AppColor.contentTray).frame(width: 22, height: 22).offset(x: -11)
                Spacer()
                Circle().fill(AppColor.contentTray).frame(width: 22, height: 22).offset(x: 11)
            }
        }
        .frame(height: 22)
        .padding(.vertical, -10)
        .accessibilityHidden(true)
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: rect.minX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            return path
        }
    }
}

#Preview("Trip ticket") {
    TripTicket(count: "12", label: "chuyến đã đi", stubs: (.init(value: "38", label: "ngày"), .init(value: "9", label: "tỉnh thành"))) {
        Image(systemName: Icon.heart)
    }
    .padding()
    .background(AppColor.contentTray)
}

import CoreModel
import CoreModelUI
import DesignSystem
import SwiftUI
import TripDomain

struct TripInfoSection: View {
    let trip: Trip

    var body: some View {
        TripCard(
            icon: trip.icon, color: trip.color, title: trip.title,
            lines: [
                TripText.datesAndDestination(trip),
                tr("tse_info_currency_timezone", ["currency": trip.baseCurrency.rawValue, "timezone": trip.timezone]),
            ]
        ) {
            Tag(TripText.status(trip))
        }
        if !trip.description.isEmpty {
            Card { Text(trip.description).typeStyle(.body).foregroundStyle(AppColor.onSurfaceMuted) }
        }
    }
}

/// Owner only; hidden when archived (ChangeTripStatusUseCase.available).
struct TripLifecycleSection: View {
    let state: TripSettingsUiState
    let onIntent: (TripSettingsIntent) -> Void

    var body: some View {
        if !state.transitions.isEmpty {
            SectionHeader(tr("tse_section_lifecycle"))
            GroupedSection {
                ForEach(state.transitions, id: \.self) { transition in
                    if transition != state.transitions.first { RowDivider() }
                    Button { onIntent(.transitionTapped(transition)) } label: {
                        ListRow(title: title(transition), leadingIcon: icon(transition), showsChevron: true)
                    }
                    .buttonStyle(.plain)
                    .disabled(!state.canAct)
                }
            }
        }
    }

    private func title(_ transition: TripTransition) -> String {
        switch transition {
        case .start: tr("tse_start")
        case .end: tr("tse_end")
        case .reopen: tr("tse_reopen")
        }
    }

    private func icon(_ transition: TripTransition) -> String {
        switch transition {
        case .start: Icon.play
        case .end: Icon.flag
        case .reopen: Icon.retry
        }
    }
}

/// Everyone sees the trip rates; only the Owner adds / edits them (FR-TRIP-10).
struct FxRatesSection: View {
    let trip: Trip
    let state: TripSettingsUiState
    let onIntent: (TripSettingsIntent) -> Void

    var body: some View {
        SectionHeader(tr("tse_fx_rates")) {
            if state.isOwner && !trip.lockState.isReadOnly {
                SmallButton(tr("tse_fx_add"), icon: Icon.add) { onIntent(.addRateTapped) }.disabled(!state.canAct)
            }
        }
        if state.rates.isEmpty {
            Text(tr("tse_fx_empty")).typeStyle(.caption).foregroundStyle(AppColor.onSurfaceMuted)
        } else {
            GroupedSection {
                ForEach(state.rates) { rate in
                    if rate.currency != state.rates.first?.currency { RowDivider() }
                    Button { onIntent(.editRateTapped(rate.currency)) } label: { row(rate) }
                        .buttonStyle(.plain)
                        .disabled(!state.isOwner || !state.canAct || trip.lockState.isReadOnly)
                }
            }
        }
    }

    private func row(_ rate: FxRate) -> some View {
        HStack {
            Text(tr("tse_fx_unit", ["currency": rate.currency.rawValue])).typeStyle(.body)
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(rateText(rate.rateToBase)).typeStyle(.bodyStrong)
                if let reference = rate.reference {
                    Text(tr("tse_fx_reference", ["rate": rateText(reference)])).typeStyle(.caption)
                        .foregroundStyle(AppColor.onSurfaceMuted)
                }
            }
        }
        .frame(minHeight: TouchTarget.row)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    /// "25.400 VND". ponytail: no currency-exponent formatting here (FeatureTrips does not depend on Money).
    private func rateText(_ rate: DecimalNumber) -> String {
        let number = rate.scale == 0 ? rate.mantissa.formatted() : rate.description
        return tr("common_dot_join", ["a": number, "b": trip.baseCurrency.rawValue])
    }
}

/// Archive, transfer, leave, delete — destructive last (SCR-022 §5).
struct TripAdminSection: View {
    let trip: Trip
    let state: TripSettingsUiState
    let onIntent: (TripSettingsIntent) -> Void

    var body: some View {
        SectionHeader(tr("tse_section_other"))
        GroupedSection {
            if state.isOwner {
                if trip.isArchived {
                    action(tr("tse_unarchive"), Icon.archive) { onIntent(.unarchiveTapped) }
                } else {
                    action(tr("tse_archive"), Icon.archive) { onIntent(.archiveTapped) }
                }
                RowDivider()
                action(tr("tse_transfer_owner"), Icon.userSettings) { onIntent(.transferTapped) }
                RowDivider()
            }
            action(tr("tse_leave"), Icon.logout) { onIntent(.leaveTapped) }
            if state.isOwner {
                RowDivider()
                action(tr("tse_delete"), Icon.delete, tone: .danger) { onIntent(.deleteTapped) }
            }
        }
    }

    private func action(_ title: String, _ icon: String, tone: ListRow.Tone = .normal, _ perform: @escaping () -> Void) -> some View {
        Button(action: perform) { ListRow(title: title, leadingIcon: icon, showsChevron: true, tone: tone) }
            .buttonStyle(.plain)
            .disabled(!state.canAct)
            .opacity(state.canAct ? 1 : 0.4)
    }
}

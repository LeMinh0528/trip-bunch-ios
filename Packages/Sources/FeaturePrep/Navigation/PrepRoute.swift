import CoreModel
import PrepDomain
import SwiftUI
import TripDomain

/// Public entry of FeaturePrep (SCR-036): the "Chuẩn bị" tab body under the SCR-028 band; the App hands it to the
/// trip detail through `TripTabsContent`.
public struct PrepDependencies {
    let prep: any PrepRepository
    let observeTripMembers: ObserveTripMembersUseCase

    public init(prep: any PrepRepository, observeTripMembers: ObserveTripMembersUseCase) {
        self.prep = prep
        self.observeTripMembers = observeTripMembers
    }
}

@MainActor
public func prepView(_ tripId: TripID, dependencies d: PrepDependencies) -> some View {
    PrepView(viewModel: PrepViewModel(tripId: tripId, prep: d.prep, observeTripMembers: d.observeTripMembers))
}

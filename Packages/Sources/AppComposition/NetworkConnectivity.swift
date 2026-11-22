import CoreModel
import Foundation
import Network

/// `Connectivity` backed by NWPathMonitor (platform state, MOBILE §2).
/// `@unchecked`: the monitor is configured once in init and only cancelled in deinit.
final class NetworkConnectivity: Connectivity, @unchecked Sendable {
    private let monitor = NWPathMonitor()
    private let state = Broadcast(true)

    init() {
        monitor.pathUpdateHandler = { [state] path in state.send(path.status == .satisfied) }
        monitor.start(queue: DispatchQueue(label: "com.capybanana.tripbunch.connectivity"))
    }

    deinit { monitor.cancel() }

    func observeIsOnline() -> AsyncStream<Bool> { state.stream().removeDuplicates() }
}

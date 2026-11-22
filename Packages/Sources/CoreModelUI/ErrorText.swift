import CoreModel
import DesignSystem

/// Shared copy of the error patterns (SRS error-states: E2/E3/E7). UI branches on `AppError.Code` only.
public enum ErrorText {
    /// E3 snackbar: "{what}. Kiểm tra mạng rồi thử lại." etc. `what` is the action-specific key text
    /// (e.g. `tr("mem_err_approve", ["name": "Thảo"])`).
    public static func e3(_ what: String, error: Error) -> String {
        switch (error as? AppError)?.code {
        case .rateLimited: tr("err_e3_rate_limited", ["what": what])
        case .network, .offline: tr("err_e3_network", ["what": what])
        case .localWriteFailed: tr("err_local_write_failed")
        default: tr("err_e3_server", ["what": what])
        }
    }

    /// E7 body for a first load that failed with nothing cached.
    public static func loadBody(_ error: Error) -> String {
        switch (error as? AppError)?.code {
        case .offline, .network: tr("err_load_offline_body")
        default: tr("err_load_server_body")
        }
    }

    /// True for errors that should be shown as "Cần mạng…" rather than a failure.
    public static func isOffline(_ error: Error) -> Bool {
        let code = (error as? AppError)?.code
        return code == .offline || code == .network
    }
}

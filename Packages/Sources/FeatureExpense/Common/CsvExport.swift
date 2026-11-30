import CoreModel
import CoreModelUI
import CoreTransferable
import DesignSystem
import ExpenseDomain
import Foundation
import SettlementDomain
import TripDomain
import UniformTypeIdentifiers

/// CSV built on device (FR-EXP-23), written to a temp file only when the share sheet asks for it.
struct CsvFile: Transferable, Equatable, Sendable {
    let fileName: String
    let text: String
    /// Unsynced expenses included (`csv_info_unsynced`).
    let unsyncedCount: Int

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .commaSeparatedText) { file in
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(file.fileName)
            // UTF-8 BOM so spreadsheet apps detect Vietnamese text.
            try Data(("\u{FEFF}" + file.text).utf8).write(to: url, options: .atomic)
            return SentTransferredFile(url)
        }
    }
}

enum CsvExport {
    static func make(
        trip: Trip, members: [TripMember], expenses: [Expense], balances: TripBalances, using export: ExportTripCsvUseCase
    ) -> CsvFile {
        let base = trip.baseCurrency.rawValue
        let labels = ExportTripCsvUseCase.Labels(
            date: tr("csv_col_date"), item: tr("csv_col_item"), category: tr("csv_col_category"),
            kind: tr("csv_col_kind"), originalAmount: tr("csv_col_original_amount"),
            originalCurrency: tr("csv_col_original_currency"), fx: tr("csv_col_fx"),
            amountBase: tr("csv_col_amount_base", ["currency": base]),
            paidColumn: { tr("csv_col_paid", ["name": $0]) },
            shareColumn: { tr("csv_col_share", ["name": $0]) },
            total: tr("csv_row_total"), settled: tr("csv_row_settled"), remaining: tr("csv_row_remaining"),
            categoryName: { $0?.label ?? "" },
            kindName: { $0 == .transfer ? tr("ext_kind_transfer") : tr("exf_kind_expense") }
        )
        let text = export(trip: trip, members: members, expenses: expenses, balances: balances, labels: labels)
        let fileName = tr("csv_file_name", ["trip": trip.title, "date": LocalDate(Date(), in: trip.timeZone).description])
            .replacingOccurrences(of: "/", with: "-")
        return CsvFile(fileName: fileName, text: text, unsyncedCount: expenses.filter { $0.syncStatus != .synced }.count)
    }
}

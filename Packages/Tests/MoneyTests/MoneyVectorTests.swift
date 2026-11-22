import CoreModel
import Foundation
import Money
import XCTest

/// Runs the shared vectors copied from the spec repo (ADR-014 §5). Path: <repo>/testdata/vectors.
final class MoneyVectorTests: XCTestCase {
    private func cases(_ file: String) throws -> [[String: Any]] {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("testdata/vectors/\(file)"))
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        return try XCTUnwrap(json["cases"] as? [[String: Any]])
    }

    private func int(_ value: Any?) -> Int64 { (value as? NSNumber)?.int64Value ?? 0 }
    private func decimal(_ value: Any?) throws -> DecimalNumber {
        try XCTUnwrap(DecimalNumber(string: try XCTUnwrap(value as? String)))
    }

    func testConvert() throws {
        for testCase in try cases("convert/basic.json") {
            let input = try XCTUnwrap(testCase["input"] as? [String: Any])
            let expected = try XCTUnwrap(testCase["expected"] as? [String: Any])
            let base = try Conversion.toBase(
                amount: int(input["amount"]),
                currency: CurrencyCode(try XCTUnwrap(input["currency"] as? String)),
                base: CurrencyCode(try XCTUnwrap(input["base_currency"] as? String)),
                rate: try decimal(input["fx_rate"])
            )
            XCTAssertEqual(base, int(expected["amount_base"]), "\(testCase["name"] ?? "")")
        }
    }

    func testSplit() throws {
        for testCase in try cases("split/basic.json") {
            let name = "\(testCase["name"] ?? "")"
            let input = try XCTUnwrap(testCase["input"] as? [String: Any])
            let expected = try XCTUnwrap(testCase["expected"] as? [String: Any])
            let payerRows = try XCTUnwrap(input["payers"] as? [[String: Any]])
            let splitRows = try XCTUnwrap(input["splits"] as? [[String: Any]])
            let payers = Dictionary(uniqueKeysWithValues: payerRows.map {
                (MemberID($0["member_id"] as? String ?? ""), int($0["amount"]))
            })
            let ids = splitRows.map { MemberID($0["member_id"] as? String ?? "") }
            let split: SplitInput
            switch input["split_method"] as? String {
            case "equal": split = .equal(ids)
            case "exact": split = .exact(Dictionary(uniqueKeysWithValues: zip(ids, splitRows.map { int($0["input_value"]) })))
            case "percent": split = .percent(Dictionary(uniqueKeysWithValues: zip(ids, try splitRows.map { try decimal($0["input_value"]) })))
            default: split = .shares(Dictionary(uniqueKeysWithValues: zip(ids, try splitRows.map { try decimal($0["input_value"]) })))
            }
            let result = try Split.expense(
                amount: int(input["amount"]),
                currency: CurrencyCode(input["currency"] as? String ?? ""),
                base: CurrencyCode(input["base_currency"] as? String ?? ""),
                rate: try decimal(input["fx_rate"]),
                payers: payers,
                split: split
            )
            XCTAssertEqual(result.amountBase, int(expected["amount_base"]), name)
            for (key, lines) in [("payers", result.payers), ("splits", result.splits)] {
                let rows = try XCTUnwrap(expected[key] as? [[String: Any]])
                XCTAssertEqual(lines.count, rows.count, name)
                for (line, row) in zip(lines, rows) {
                    XCTAssertEqual(line.memberId.rawValue, row["member_id"] as? String, name)
                    XCTAssertEqual(line.amount, int(row["amount"]), "\(name) \(key) amount")
                    XCTAssertEqual(line.amountBase, int(row["amount_base"]), "\(name) \(key) amount_base")
                }
            }
        }
    }

    func testSettle() throws {
        for testCase in try cases("settle/basic.json") {
            let input = try XCTUnwrap(testCase["input"] as? [String: Any])
            let expected = try XCTUnwrap(testCase["expected"] as? [String: Any])
            let balances = try XCTUnwrap(input["balances"] as? [String: Any])
            let result = Settle.minimize(Dictionary(uniqueKeysWithValues: balances.map { (MemberID($0.key), int($0.value)) }))
            let rows = try XCTUnwrap(expected["settlements"] as? [[String: Any]])
            XCTAssertEqual(result, rows.map {
                Transfer(from: MemberID($0["from_member_id"] as? String ?? ""),
                         to: MemberID($0["to_member_id"] as? String ?? ""), amount: int($0["amount"]))
            }, "\(testCase["name"] ?? "")")
        }
    }

    func testBalanceSumsToZero() {
        let (m1, m2, m3) = (MemberID("m1"), MemberID("m2"), MemberID("m3"))
        let balances = Settle.balances(
            members: [m1, m2, m3],
            expenses: [LedgerExpense(payersBase: [m1: 300], splitsBase: [m1: 100, m2: 100, m3: 100])],
            paidSettlements: [Transfer(from: m2, to: m1, amount: 100)]
        )
        XCTAssertEqual(balances, [m1: 100, m2: 0, m3: -100])
    }
}

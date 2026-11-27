import DesignSystem
import Foundation
import SwiftUI

/// SCR-004 "Múi giờ" (create only): search, "Theo máy" (device zone), then every IANA zone by GMT offset then city.
/// Same frame as the currency sheet; tapping a row selects and closes. Names come from the platform (no keys).
struct TimezonePickerSheet: View {
    let selected: String
    let onSelect: (String) -> Void
    let onClose: () -> Void
    @State private var query = ""

    private static let all: [Zone] = TimeZone.knownTimeZoneIdentifiers.compactMap(Zone.init)
        .sorted { ($0.offset, $0.city) < ($1.offset, $1.city) }

    var body: some View {
        SheetScaffold(tr("trf_field_timezone"), subtitle: tr("trf_timezone_sheet_hint"), onClose: onClose) {
            SearchField(tr("trf_timezone_search_hint"), text: $query)
            if query.isEmpty {
                SectionHeader(tr("trf_timezone_device"))
                list(Zone(TimeZone.current.identifier).map { [$0] } ?? [])
                SectionHeader(tr("trf_timezone_all"))
                list(Self.all)
            } else {
                let matches = Self.all.filter { $0.matches(query) }
                if matches.isEmpty {
                    Text(tr("trf_timezone_no_result")).typeStyle(.bodyMedium).foregroundStyle(AppColor.onSurfaceVariant)
                        .padding(.vertical, Spacing.lg)
                } else {
                    list(matches)
                }
            }
        }
    }

    private func list(_ zones: [Zone]) -> some View {
        GroupedSection(isBare: true) {
            LazyVStack(spacing: 0) {
                ForEach(zones) { zone in
                    Button { onSelect(zone.id) } label: {
                        HStack(spacing: Spacing.md) {
                            OffsetTile(text: zone.offsetLabel)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(zone.city).typeStyle(.titleSmall).foregroundStyle(AppColor.onSurface)
                                Text(zone.detail).typeStyle(.bodySmall).foregroundStyle(AppColor.onSurfaceVariant).lineLimit(1)
                            }
                            Spacer()
                            RadioIndicator(isOn: zone.id == selected)
                        }
                        .padding(.vertical, Spacing.md)  // `.list > .row` 12/0
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(zone.id == selected ? .isSelected : [])
                    if zone.id != zones.last?.id { RowDivider() }
                }
            }
        }
    }
}

/// "GMT / +7" square of a zone row (wireframe `.cur.tz`).
private struct OffsetTile: View {
    let text: String

    var body: some View {
        VStack(spacing: 0) {
            Text(verbatim: "GMT").font(TypeStyle.labelSmall.font(size: 9)).opacity(0.7)
            Text(text).typeStyle(.labelSmall).monospacedDigit()
        }
        // `.cur`: tray-colour 40×32 tile, on-primary-container text.
        .foregroundStyle(AppColor.onPrimaryContainer)
        .frame(width: 40, height: 32)
        .background(AppColor.surface, in: RoundedRectangle(cornerRadius: Radius.sm))
        .accessibilityHidden(true)
    }
}

private struct Zone: Identifiable {
    let id: String
    let offset: Int
    let city: String
    let name: String

    init?(_ identifier: String) {
        guard let zone = TimeZone(identifier: identifier) else { return nil }
        id = identifier
        offset = zone.secondsFromGMT()
        city = identifier.split(separator: "/").last.map { $0.replacingOccurrences(of: "_", with: " ") } ?? identifier
        name = zone.localizedName(for: .generic, locale: .current) ?? ""
    }

    /// "+7", "+5:30", "−5", "+0" (current offset, daylight saving included).
    var offsetLabel: String {
        let minutes = abs(offset) / 60
        let sign = offset < 0 ? "\u{2212}" : "+"
        return minutes % 60 == 0 ? "\(sign)\(minutes / 60)" : String(format: "%@%d:%02d", sign, minutes / 60, minutes % 60)
    }

    /// "Asia/Ho_Chi_Minh · Giờ Đông Dương"; only the id when the name repeats the city.
    var detail: String {
        name.isEmpty || name == city ? id : tr("common_dot_join", ["a": id, "b": name])
    }

    /// Case and diacritic insensitive on city, zone name and IANA id.
    func matches(_ query: String) -> Bool {
        let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
        return [city, name, id].contains { $0.range(of: query, options: options) != nil }
    }
}

#Preview("Timezone") {
    TimezonePickerSheet(selected: "Asia/Ho_Chi_Minh", onSelect: { _ in }, onClose: {})
}

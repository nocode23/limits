import Foundation
import Testing
@testable import Limits

@Suite("ISO8601 parsing")
struct ISO8601Tests {
    @Test func parsesTimestampWithFractionalSeconds() {
        let date = ISO8601.parse("2026-08-08T20:59:59.172162+00:00")
        #expect(date != nil)
    }

    @Test func parsesTimestampWithoutFractionalSeconds() {
        let date = ISO8601.parse("2026-08-08T20:59:59+00:00")
        #expect(date != nil)
    }

    @Test func matchesKnownInstant() {
        let date = ISO8601.parse("2026-08-08T20:59:59+00:00")
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let components = DateComponents(year: 2026, month: 8, day: 8, hour: 20, minute: 59, second: 59)
        #expect(date == calendar.date(from: components))
    }

    @Test func returnsNilForGarbage() {
        #expect(ISO8601.parse("not a date") == nil)
        #expect(ISO8601.parse("") == nil)
    }
}

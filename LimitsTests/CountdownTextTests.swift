import Testing
@testable import Limits

@Suite("CountdownText formatting")
struct CountdownTextTests {
    @Test func formatsHoursMinutesSecondsUnderADay() {
        #expect(CountdownText.format(remaining: 3661) == "01:01:01")
    }

    @Test func padsSingleDigitComponents() {
        #expect(CountdownText.format(remaining: 65) == "00:01:05")
    }

    @Test func switchesToDaysAndHoursAtOneDay() {
        #expect(CountdownText.format(remaining: 90_000) == "1D 1H")
    }

    @Test func staysInClockFormatJustUnderADay() {
        #expect(CountdownText.format(remaining: 86_399) == "23:59:59")
    }

    @Test func clampsPastDeadlineToZero() {
        #expect(CountdownText.format(remaining: -100) == "00:00:00")
    }
}

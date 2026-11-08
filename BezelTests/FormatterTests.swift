import Foundation
import Testing
@testable import Bezel

struct FormatterTests {
    private let en = Locale(identifier: "en_US")

    @Test func timingRateRoundsToOneDecimalWithSign() {
        #expect(TimingRateFormatter.string(secondsPerDay: 1.72, locale: en) == "+1.7 s/day")
        #expect(TimingRateFormatter.string(secondsPerDay: -0.86, locale: en) == "-0.9 s/day")
        #expect(TimingRateFormatter.string(secondsPerDay: -0.04, locale: en) == "0.0 s/day")
    }

    @Test func percentageIsSigned() {
        #expect(PercentageFormatter.signedString(fromFraction: 0.074, locale: en) == "+7.4%")
        #expect(PercentageFormatter.signedString(fromFraction: -0.05, locale: en) == "-5.0%")
    }

    @Test func moneyUsesWholeUnits() {
        let formatter = MoneyFormatter(currencyCode: "EUR", locale: en)
        #expect(formatter.string(from: 14_650) == "€14,650")
        #expect(formatter.signedString(from: 2_150) == "+€2,150")
    }

    @Test func enumTitlesSplitCamelCase() {
        #expect(MovementType.springDrive.title == "Spring Drive")
        #expect(TimingPosition.onWrist.title == "On Wrist")
    }
}

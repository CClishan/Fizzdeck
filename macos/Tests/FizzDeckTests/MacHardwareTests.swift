import Foundation
import XCTest
@testable import FizzDeck

final class MacHardwareTests: XCTestCase {
    func testModernMacsUseReportedHardwareFamily() {
        for (name, identifier, family) in [
            ("Mac mini", "Mac18,5", MacHardwareFamily.mini),
            ("Mac Studio", "Mac16,9", .studio),
            ("MacBook Air", "Mac16,12", .bookAir),
            ("MacBook Pro", "Mac16,8", .bookPro),
            ("iMac", "Mac16,2", .iMac),
            ("Mac Pro", "Mac14,8", .pro),
        ] {
            let profile = Data("""
            {"SPHardwareDataType":[{"machine_name":"\(name)","machine_model":"\(identifier)"}]}
            """.utf8)
            let hardware = MacHardware.fromProfile(profile)
            XCTAssertEqual(hardware.family, family)
            XCTAssertEqual(hardware.identifier, identifier)
        }
    }

    func testReportFailureKeepsRecognizableIdentifiersAndDoesNotGuessOpaqueOnes() {
        let older = MacHardware.fromProfile(Data("truncated".utf8), fallback: "Macmini9,1")
        XCTAssertEqual(older.family, .mini)
        XCTAssertEqual(older.family.iconNames(identifier: older.identifier).first, "com.apple.macmini-2020")
        XCTAssertEqual(MacHardwareFamily.mini.iconNames(identifier: "Mac18,5").first, "com.apple.macmini-2024")
        XCTAssertEqual(MacHardware.fromProfile(nil, fallback: "MacBookPro18,1").family, .bookPro)
        XCTAssertEqual(MacHardware.fromProfile(nil, fallback: "VirtualMac2,1").family, .unknown)
        XCTAssertEqual(MacHardware.fromProfile(nil, fallback: "Mac42,1").family, .unknown)
    }
}

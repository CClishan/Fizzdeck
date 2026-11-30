import UniformTypeIdentifiers
import XCTest
@testable import FizzDeck

final class DiscoveryMacTests: XCTestCase {
    func testFinderResolvesDifferentHardwareFamilies() throws {
        let mini = try XCTUnwrap(DiscoveryMac.deviceType(for: "Macmini9,1"))
        let studio = try XCTUnwrap(DiscoveryMac.deviceType(for: "Mac13,1"))
        XCTAssertTrue(mini.conforms(to: try XCTUnwrap(UTType("com.apple.macmini"))))
        XCTAssertNotEqual(mini, studio)
    }

    func testUnknownMachineDoesNotGetAnotherModelsArtwork() {
        XCTAssertNil(DiscoveryMac.deviceType(for: "FizzUnknown999,99"))
    }
}

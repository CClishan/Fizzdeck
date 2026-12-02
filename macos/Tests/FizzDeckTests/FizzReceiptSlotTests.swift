import SwiftUI
import XCTest
@testable import FizzDeck

final class FizzReceiptSlotTests: XCTestCase {
    func testReduceMotionStartsAtTheSettledOffset() {
        XCTAssertEqual(FizzReceiptMotion.initialOffset(cardHeight: 260, reduceMotion: true), 0)
        XCTAssertEqual(FizzReceiptMotion.initialOffset(cardHeight: 22, reduceMotion: true), 0)
        XCTAssertEqual(FizzReceiptMotion.initialOffset(cardHeight: 0, reduceMotion: true), 0)
    }

    func testACardShorterThanThePeekDoesNotTravelOutward() {
        for height in [CGFloat(0), 8, 22] {
            let offset = FizzReceiptMotion.initialOffset(cardHeight: height, reduceMotion: false)
            XCTAssertEqual(offset, 0)
            XCTAssertLessThanOrEqual(offset, 0)
        }
    }

    func testARegularCardLeavesATwentyTwoPointEdge() {
        let offset = FizzReceiptMotion.initialOffset(cardHeight: 260, reduceMotion: false)
        XCTAssertEqual(offset, -(260 - 22))
        XCTAssertEqual(
            FizzReceiptMotion.initialOffset(cardHeight: 260, peekHeight: 22, reduceMotion: false),
            -238
        )
        XCTAssertEqual(260 + offset, 22)
    }

    func testReceiptMouthIsNarrowerThanTheCardAndSquareOnTop() {
        XCTAssertEqual(FizzReceiptMotion.slotHeight, 8)
        XCTAssertEqual(FizzReceiptMotion.tuck, 4)
        XCTAssertEqual(FizzReceiptMotion.cardSideInset, 8)
        XCTAssertEqual(FizzReceiptMotion.mouthShadow, 10)
        XCTAssertLessThan(FizzReceiptMotion.tuck, FizzReceiptMotion.slotHeight)

        XCTAssertFalse(EnvironmentValues().fizzInReceiptSlot)
        var values = EnvironmentValues()
        values.fizzInReceiptSlot = true
        XCTAssertTrue(values.fizzInReceiptSlot)

        let rect = CGRect(x: 0, y: 0, width: 120, height: 80)
        let slotted = FizzSlottedCardShape(inReceiptSlot: true).path(in: rect)
        let rounded = FizzSlottedCardShape(inReceiptSlot: false).path(in: rect)
        XCTAssertTrue(slotted.contains(CGPoint(x: 0.5, y: 0.5)))
        XCTAssertFalse(rounded.contains(CGPoint(x: 0.5, y: 0.5)))
        XCTAssertFalse(slotted.contains(CGPoint(x: 0.5, y: rect.maxY - 0.5)))
        XCTAssertTrue(slotted.contains(CGPoint(x: 20, y: rect.maxY - 4)))
        XCTAssertTrue(rounded.contains(CGPoint(x: rect.midX, y: 2)))
    }
}

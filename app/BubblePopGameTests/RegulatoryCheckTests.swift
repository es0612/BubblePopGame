//
//  RegulatoryCheckTests.swift
//  BubblePopGameTests
//
//  #115: 規制の判定（requiredRegulatoryFeatures の件数）を、広告を止めるかに写す。
//  本物の AgeRangeService は呼ばない。
//

import Testing
@testable import BubblePopGame

@Suite("規制の判定 (#115)")
struct RegulatoryCheckTests {

    @Test("判定できない（nil）は unknown で、広告を止めない")
    func unknownDoesNotBlock() {
        #expect(RegulatoryCheck.status(featureCount: nil) == .unknown)
        #expect(RegulatoryStatus.unknown.blocksAds == false)
    }

    @Test("規制が 0 件なら notRegulated で、広告を止めない")
    func emptyDoesNotBlock() {
        #expect(RegulatoryCheck.status(featureCount: 0) == .notRegulated)
        #expect(RegulatoryStatus.notRegulated.blocksAds == false)
    }

    @Test("規制が 1 件以上なら regulated で、広告を止める", arguments: [1, 3])
    func anyFeatureBlocks(count: Int) {
        #expect(RegulatoryCheck.status(featureCount: count) == .regulated)
        #expect(RegulatoryStatus.regulated.blocksAds == true)
    }
}

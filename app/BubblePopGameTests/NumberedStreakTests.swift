//
//  NumberedStreakTests.swift
//  BubblePopGameTests
//
//  #105: 数字モードで数字のない泡を割っても連続（currentStreak）が伸び、
//  連続 3 以上で付く数字の泡のボーナス（+50%）が付きやすくなっていた。
//  数字モードの連続は、数字の泡を正しい順に割ったときだけ伸ばす。
//

import Testing
import SwiftData
import SwiftUI
@testable import BubblePopGame

@MainActor
@Suite("数字モードの連続は数字の泡だけで伸びる (#105)")
struct NumberedStreakTests {

    static let a = CGPoint(x: 80, y: 300)
    static let b = CGPoint(x: 200, y: 300)
    static let c = CGPoint(x: 320, y: 300)

    static func makeNumbered() throws -> GameViewModel {
        let vm = try PopRefillTests.makeViewModel(mode: "numbered")
        vm.currentNumberSet = [1, 2, 3]
        vm.currentNumberIndex = 0
        vm.nextExpectedNumber = 1
        return vm
    }

    @Test("数字のない泡を 2 個割っても、連続は 0 のまま")
    func normalBubblesDoNotExtendStreak() throws {
        let vm = try Self.makeNumbered()
        vm.bubbles = [
            PopRefillTests.bubble(at: Self.a),
            PopRefillTests.bubble(at: Self.b),
            PopRefillTests.bubble(at: Self.c, type: .numbered, number: 1)
        ]

        vm.handleBubbleTap(at: Self.a)
        vm.handleBubbleTap(at: Self.b)

        #expect(vm.currentStreak == 0)
        #expect(vm.bestStreak == 0)
    }

    @Test("数字のない泡 2 個 → 数字の泡 1 の順に割ると、連続は 1（ボーナスが付く 3 に届かない）")
    func numberedBubbleAfterNormalsStartsFromOne() throws {
        let vm = try Self.makeNumbered()
        vm.bubbles = [
            PopRefillTests.bubble(at: Self.a),
            PopRefillTests.bubble(at: Self.b),
            PopRefillTests.bubble(at: Self.c, type: .numbered, number: 1)
        ]

        vm.handleBubbleTap(at: Self.a)
        vm.handleBubbleTap(at: Self.b)
        vm.handleBubbleTap(at: Self.c)

        #expect(vm.currentStreak == 1)
    }

    @Test("ノーマルモードでは、今までどおり泡を割るたびに連続が伸びる")
    func normalModeStillExtendsStreak() throws {
        let vm = try PopRefillTests.makeViewModel(mode: "normal")
        vm.bubbles = [
            PopRefillTests.bubble(at: Self.a),
            PopRefillTests.bubble(at: Self.b)
        ]

        vm.handleBubbleTap(at: Self.a)
        vm.handleBubbleTap(at: Self.b)

        #expect(vm.currentStreak == 2)
    }
}

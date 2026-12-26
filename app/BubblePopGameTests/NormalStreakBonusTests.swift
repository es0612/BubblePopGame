//
//  NormalStreakBonusTests.swift
//  BubblePopGameTests
//
//  #69: ノーマルモードの連続ボーナスが、Int の割り算（1 / 2）で常に 0 点になっていた。
//  5 個目からの連続で、1 個につき 1 点のボーナスが付くことを守る。
//

import Testing
import SwiftUI
@testable import BubblePopGame

@MainActor
@Suite("ノーマルモードの連続ボーナス (#69)")
struct NormalStreakBonusTests {

    static let empty = CGPoint(x: 600, y: 900)

    /// 当たり判定が重ならない間隔で並べた位置
    static func points(_ count: Int) -> [CGPoint] {
        (0..<count).map { CGPoint(x: 100 + CGFloat($0) * 100, y: 300) }
    }

    @Test("4 連続までは 1 個 1 点、5 個目からは 1 個 2 点",
          arguments: [(4, 4), (5, 6), (6, 8)])
    func bonusStartsAtFifthPop(pops: Int, expectedScore: Int) throws {
        let vm = try NormalModeChainTests.makeViewModel()
        let points = Self.points(pops)
        vm.bubbles = points.map { NormalModeChainTests.bubble(at: $0) }

        points.forEach { vm.handleBubbleTap(at: $0) }

        #expect(vm.currentStreak == pops)
        #expect(vm.score == expectedScore)
    }

    @Test("空振りで連続が切れると、ボーナスも付かなくなる")
    func missStopsBonus() throws {
        let vm = try NormalModeChainTests.makeViewModel()
        let points = Self.points(6)
        vm.bubbles = points.map { NormalModeChainTests.bubble(at: $0) }

        points.prefix(5).forEach { vm.handleBubbleTap(at: $0) }
        vm.handleBubbleTap(at: Self.empty)
        vm.handleBubbleTap(at: points[5])

        #expect(vm.currentStreak == 1)
        #expect(vm.score == 7) // 5 個 + ボーナス 1 + 切れた後の 1 個
    }

    @Test("数字モードの数字のない泡には、連続中でもボーナスを付けない")
    func numberedModePlainBubbleHasNoBonus() throws {
        let vm = try NumberedStreakTests.makeNumbered()
        vm.currentStreak = 5
        vm.bubbles = [PopRefillTests.bubble(at: NumberedStreakTests.a)]

        vm.handleBubbleTap(at: NumberedStreakTests.a)

        #expect(vm.score == 1)
    }
}

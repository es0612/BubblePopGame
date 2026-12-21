//
//  PoppingBubbleTapTests.swift
//  BubblePopGameTests
//
//  #140: 割れている途中（0.3 秒）の泡をもう一度たたいても空振りにしない。
//  そのタッチは何もしなかった扱いで、総タップ数にも数えず、チェーンも切らない（PO 判断 2026-12-21、案 (a)）。
//  本当の空振りは今までどおりチェーンが切れる（#67）。
//

import Testing
import SwiftData
import SwiftUI
@testable import BubblePopGame

@MainActor
@Suite("割れかけの泡へのタッチは数えない (#140)")
struct PoppingBubbleTapTests {

    static let first = NormalModeChainTests.first
    static let empty = NormalModeChainTests.empty

    @Test("同じ泡を 2 回続けてたたいても、チェーンは 1 のまま・タップは 1 回と数える")
    func doubleTapOnPoppingBubbleIsIgnored() throws {
        let vm = try NormalModeChainTests.makeViewModel()
        vm.bubbles = [NormalModeChainTests.bubble(at: Self.first)]

        vm.handleBubbleTap(at: Self.first)
        vm.handleBubbleTap(at: Self.first)

        #expect(vm.currentStreak == 1)
        #expect(vm.bestStreak == 1)
        #expect(vm.totalTaps == 1)
        #expect(vm.successfulTaps == 1)
        #expect(vm.bubblesPopped == 1)
        #expect(vm.calculateAccuracy() == 1.0)
    }

    @Test("割れかけの泡の下に別の泡があれば、それが割れる")
    func bubbleUnderPoppingBubbleStillPops() throws {
        let vm = try NormalModeChainTests.makeViewModel()
        vm.bubbles = [
            NormalModeChainTests.bubble(at: Self.first),
            NormalModeChainTests.bubble(at: Self.first)
        ]

        vm.handleBubbleTap(at: Self.first)
        vm.handleBubbleTap(at: Self.first)

        #expect(vm.bubblesPopped == 2)
        #expect(vm.currentStreak == 2)
        #expect(vm.totalTaps == 2)
        #expect(vm.successfulTaps == 2)
        #expect(vm.bubbles.allSatisfy { $0.isPopping })
    }

    @Test("割れかけの泡から外れた本当の空振りは、今までどおりチェーンを切り、タップに数える")
    func realMissStillResetsChain() throws {
        let vm = try NormalModeChainTests.makeViewModel()
        vm.bubbles = [NormalModeChainTests.bubble(at: Self.first)]

        vm.handleBubbleTap(at: Self.first)
        vm.handleBubbleTap(at: Self.empty)

        #expect(vm.currentStreak == 0)
        #expect(vm.totalTaps == 2)
        #expect(vm.successfulTaps == 1)
    }

    @Test("数字順モードでも、割れかけの泡へのタッチはタップに数えない")
    func numberedModeIgnoresTapOnPoppingBubble() throws {
        let vm = try NumberedStreakTests.makeNumbered()
        vm.bubbles = [PopRefillTests.bubble(at: NumberedStreakTests.a)]

        vm.handleBubbleTap(at: NumberedStreakTests.a)
        vm.handleBubbleTap(at: NumberedStreakTests.a)

        #expect(vm.totalTaps == 1)
        #expect(vm.successfulTaps == 1)
        #expect(vm.bubblesPopped == 1)
    }
}

//
//  BubbleDriftTests.swift
//  BubblePopGameTests
//
//  Issue #93: どの遊び方でも泡が止まらないよう、速さに下限を置くテスト
//

import Testing
import Foundation
import SwiftUI
@testable import BubblePopGame

@Suite("泡の速さの下限 (#93)")
struct BubbleDriftTests {
    // 純粋な関数
    @Test func slowBubbleIsRaisedToFloorKeepingDirection() {
        let v = BubbleDrift.velocity(CGVector(dx: 3, dy: 4), minimumSpeed: 12, fallbackAngle: 0)   // 速さ 5
        #expect(abs(hypot(v.dx, v.dy) - 12) < 0.0001)
        #expect(abs(v.dx / v.dy - 0.75) < 0.0001)          // 向きは 3:4 のまま
    }
    @Test func fastBubbleIsUnchanged() {
        #expect(BubbleDrift.velocity(CGVector(dx: 30, dy: -40), minimumSpeed: 12, fallbackAngle: 0) == CGVector(dx: 30, dy: -40))
    }
    @Test func zeroVelocityGetsFallbackDirection() {
        let v = BubbleDrift.velocity(.zero, minimumSpeed: 12, fallbackAngle: .pi / 2)
        #expect(abs(v.dx) < 0.0001); #expect(abs(v.dy - 12) < 0.0001)
    }
    @Test func nonFiniteVelocityIsReplaced() {
        let v = BubbleDrift.velocity(CGVector(dx: CGFloat.nan, dy: 1), minimumSpeed: 12, fallbackAngle: 0)
        #expect(v.dx.isFinite && v.dy.isFinite); #expect(abs(hypot(v.dx, v.dy) - 12) < 0.0001)
    }
    @Test func nonPositiveFloorChangesNothing() {
        #expect(BubbleDrift.velocity(CGVector(dx: 1, dy: 0), minimumSpeed: 0, fallbackAngle: 0) == CGVector(dx: 1, dy: 0))
        #expect(BubbleDrift.velocity(CGVector(dx: 1, dy: 0), minimumSpeed: -5, fallbackAngle: 0) == CGVector(dx: 1, dy: 0))
    }

    // BubbleServiceImpl（screenBounds は 400x800）
    @Test func floorHoldsFor30SecondsOfFrames() {
        let service = BubbleServiceImpl(screenBounds: CGRect(x: 0, y: 0, width: 400, height: 800))
        service.setMinimumSpeed(12)
        var bubbles = service.generateRandomBubbles(count: 20, screenBounds: CGRect(x: 0, y: 0, width: 400, height: 800))
        bubbles[0].velocity = .zero
        for _ in 0..<1_800 { service.updateBubbles(&bubbles) }          // 60fps の 30 秒ぶん
        #expect(bubbles.allSatisfy { hypot($0.velocity.dx, $0.velocity.dy) >= 11.999 })
    }
    @Test func withoutFloorBehaviourIsUnchanged() {                       // 下限 0 を渡したときは何も変えない（今はどの遊び方も 12 を渡す）
        let service = BubbleServiceImpl(screenBounds: CGRect(x: 0, y: 0, width: 400, height: 800))
        var bubbles = [Bubble(position: CGPoint(x: 200, y: 400), velocity: CGVector(dx: 10, dy: 0), radius: 30,
                              type: .normal, number: nil, color: .blue, alpha: 1.0, animationPhase: 0)]
        service.updateBubbles(&bubbles)
        #expect(abs(bubbles[0].velocity.dx - 9.98) < 0.0001)              // 10 * 0.998
    }
    @Test func floorCanBeTurnedOffAgain() {                               // 2 周目: 12 → 0 に戻す
        let service = BubbleServiceImpl(screenBounds: CGRect(x: 0, y: 0, width: 400, height: 800))
        service.setMinimumSpeed(12); service.setMinimumSpeed(0)
        var bubbles = [Bubble(position: CGPoint(x: 200, y: 400), velocity: CGVector(dx: 1, dy: 0), radius: 30,
                              type: .normal, number: nil, color: .blue, alpha: 1.0, animationPhase: 0)]
        service.updateBubbles(&bubbles)
        #expect(abs(bubbles[0].velocity.dx - 0.998) < 0.0001)
    }
}

//
//  TouchDownPopTests.swift
//  BubblePopGameTests
//
//  #94 (a): 泡は指を離したときでなく、指を置いた瞬間に割る。
//  1 回の指の動き（置く → なぞる → 離す／cancel）につき、置いたときの 1 回だけ割る。
//

import Testing
import CoreGraphics
@testable import BubblePopGame

@Suite("指を置いた瞬間に 1 回だけ割る (#94)")
struct TouchDownPopTests {

    let p = CGPoint(x: 100, y: 200)

    @Test("指を置いたら、その位置で割る")
    func popsOnTouchDown() {
        #expect(TouchDown.popLocation(from: nil, to: p) == p)
    }

    @Test("指を置いたままなぞっても、もう割らない")
    func doesNotPopAgainWhileMoving() {
        #expect(TouchDown.popLocation(from: p, to: CGPoint(x: 150, y: 260)) == nil)
    }

    @Test("指を離したとき（cancel を含む）は割らない")
    func doesNotPopOnRelease() {
        #expect(TouchDown.popLocation(from: p, to: nil) == nil)
    }

    @Test("離した後にもう一度置くと、また割る")
    func popsAgainOnNextTouch() {
        let released = TouchDown.popLocation(from: p, to: nil)
        let next = TouchDown.popLocation(from: nil, to: CGPoint(x: 300, y: 400))

        #expect(released == nil)
        #expect(next == CGPoint(x: 300, y: 400))
    }
}

//
//  BubbleRenderTests.swift
//  BubblePopGameTests
//
//  #99: 割れる泡が、触った場所ではなく画面の中心へ寄りながら消えていた
//       （.position の後に .scaleEffect を付けると、親いっぱいの枠の中心を基準に縮む）。
//  #81: 数字モードの数字が、泡と一緒に半透明になって読みにくかった。
//  どちらも View の描き方なので、ImageRenderer で画像にしてピクセルで確かめる。
//

import Testing
import SwiftUI
import UIKit
@testable import BubblePopGame

@MainActor
@Suite("泡の描き方 (#81 #99)")
struct BubbleRenderTests {

    struct Pixels {
        let width: Int
        let height: Int
        let rgba: [UInt8]

        func alpha(_ x: Int, _ y: Int) -> Double {
            Double(rgba[(y * width + x) * 4 + 3]) / 255.0
        }

        /// 見えているピクセル（alpha > 0.05）の重心
        var visibleCentroid: CGPoint? {
            var sx = 0.0, sy = 0.0, n = 0.0
            for y in 0..<height {
                for x in 0..<width where alpha(x, y) > 0.05 {
                    sx += Double(x); sy += Double(y); n += 1
                }
            }
            return n == 0 ? nil : CGPoint(x: sx / n, y: sy / n)
        }

        var maxAlpha: Double {
            var m = 0.0
            for y in 0..<height {
                for x in 0..<width { m = max(m, alpha(x, y)) }
            }
            return m
        }
    }

    static func render<V: View>(_ view: V, size: CGSize) throws -> Pixels {
        let renderer = ImageRenderer(content: view.frame(width: size.width, height: size.height))
        renderer.scale = 1
        let cg = try #require(renderer.cgImage)
        let w = cg.width, h = cg.height
        var buf = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = try #require(CGContext(
            data: &buf, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        // ビットマップのメモリは上の行から並ぶので、行の入れ替えは要らない
        return Pixels(width: w, height: h, rgba: buf)
    }

    static func bubble(at p: CGPoint, radius: Double, type: BubbleType = .normal,
                       number: Int? = nil, alpha: Double = 1.0) -> Bubble {
        Bubble(position: p, velocity: .zero, radius: radius, type: type, number: number,
               color: .blue, alpha: alpha, animationPhase: 0)
    }

    @Test("割れかけの泡は、触った場所（左上）で縮む。画面の中心へ寄らない (#99)")
    func poppingBubbleShrinksInPlace() throws {
        var b = Self.bubble(at: CGPoint(x: 80, y: 80), radius: 30)
        b.isPopping = true
        b.popAnimationProgress = 0.5   // 縮み率 1.2 - 0.6 = 0.6

        let px = try Self.render(BubbleView(bubble: b), size: CGSize(width: 400, height: 400))
        let c = try #require(px.visibleCentroid)

        // 画面の中心 (200,200) を基準に縮むと、重心は 200 + (80 - 200) × 0.6 = 128 あたりに来る
        #expect(abs(c.x - 80) < 8, "重心 x = \(c.x)")
        #expect(abs(c.y - 80) < 8, "重心 y = \(c.y)")
    }

    @Test("薄い泡（alpha 0.3）の上でも、数字は不透明で描かれる (#81)")
    func numberStaysOpaqueOnFaintBubble() throws {
        let b = Self.bubble(at: CGPoint(x: 100, y: 100), radius: 60, type: .numbered,
                            number: 8, alpha: 0.3)

        let px = try Self.render(BubbleView(bubble: b), size: CGSize(width: 200, height: 200))

        // 泡全体に 0.3 がかかると、どのピクセルも 0.3 前後までしか濃くならない
        #expect(px.maxAlpha > 0.9, "最も濃いピクセルの alpha = \(px.maxAlpha)")
    }
}

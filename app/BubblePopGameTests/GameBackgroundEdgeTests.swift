//
//  GameBackgroundEdgeTests.swift
//  BubblePopGameTests
//
//  Issue #158: ゲーム画面の背景が画面の端まで届かず、上下に白い帯が出る
//

import SwiftUI
import Testing
import UIKit
@testable import BubblePopGame

@MainActor
@Suite("ゲーム画面の背景は画面の端まで届く (Issue #158)")
struct GameBackgroundEdgeTests {

    /// 上下にセーフエリアがある画面に GameView を出し、左端から 4pt の列の赤成分（0〜255）を返す。
    /// 地の色は白（255）なので、背景が届いていない所は 255 になる
    private func redColumn(insets: UIEdgeInsets) throws -> [UInt8] {
        let vm = try DebugOverrideTests.makeViewModel(gameTime: 30)
        vm.gameState = .playing // onAppear でゲームの更新を始めさせない

        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.overrideUserInterfaceStyle = .light
        let host = UIHostingController(rootView: GameView(viewModel: vm))
        host.additionalSafeAreaInsets = insets
        host.view.backgroundColor = .white
        window.rootViewController = host
        window.isHidden = false
        defer {
            window.isHidden = true
            window.rootViewController = nil
        }
        window.layoutIfNeeded()

        let size = window.bounds.size
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        let cg = try #require(image.cgImage)
        let w = cg.width, h = cg.height
        var buf = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = try #require(CGContext(
            data: &buf, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        return (0..<h).map { buf[($0 * w + 4) * 4] }
    }

    @Test("上下のセーフエリアにも背景の色が付く")
    func backgroundFillsSafeArea() throws {
        let column = try redColumn(insets: UIEdgeInsets(top: 60, left: 0, bottom: 40, right: 0))
        let top = column[2]
        let middle = column[column.count / 2]
        let bottom = column[column.count - 3]

        // 画面の真ん中に色が付いていなければ、描画そのものが撮れていない
        #expect(middle < 245, "真ん中の赤 = \(middle)")
        #expect(top < 245, "上の端の赤 = \(top)")
        #expect(bottom < 245, "下の端の赤 = \(bottom)")
    }
}

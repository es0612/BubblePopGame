//
//  BubbleDrift.swift
//  BubblePopGame
//
//  Issue #93: のんびりモードで泡が止まらないよう、速さの下限を保つ純粋な関数。
//

import Foundation
import CoreGraphics

enum BubbleDrift {
    /// 泡の速度に下限を適用する。
    /// - `minimumSpeed <= 0` なら入力をそのまま返す（下限なし）。
    /// - 速さが数でない、または 0 なら、`fallbackAngle` の向きに速さ `minimumSpeed` を与える。
    /// - 0 より大きく下限より小さいなら、向きを保ったまま下限まで伸ばす。
    /// - 下限以上ならそのまま返す。
    static func velocity(_ velocity: CGVector, minimumSpeed: Double, fallbackAngle: Double) -> CGVector {
        guard minimumSpeed > 0 else { return velocity }

        let speed = hypot(velocity.dx, velocity.dy)
        if !speed.isFinite || speed == 0 {
            return CGVector(dx: cos(fallbackAngle) * minimumSpeed, dy: sin(fallbackAngle) * minimumSpeed)
        }
        if speed >= minimumSpeed { return velocity }

        let scale = minimumSpeed / speed
        return CGVector(dx: velocity.dx * scale, dy: velocity.dy * scale)
    }
}

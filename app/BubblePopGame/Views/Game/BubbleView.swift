//
//  BubbleView.swift
//  BubblePopGame
//
//  Created on 2025/08/04
//

import SwiftUI

struct BubbleView: View {
    let bubble: Bubble
    
    var body: some View {
        ZStack {
            // アニメーション付きバブル背景
            BubbleBackground(bubble: bubble)
                .rotation3DEffect(
                    .degrees(bubble.animationPhase * 5),
                    axis: (x: 0, y: 0, z: 1)
                )
                .scaleEffect(1.0 + sin(bubble.animationPhase * .pi * 0.5) * 0.05)
                .offset(
                    x: bubble.type == .numbered ? 0 : sin(bubble.animationPhase * .pi * 0.3) * 3,
                    y: bubble.type == .numbered ? 0 : cos(bubble.animationPhase * .pi * 0.25) * 2
                )
                // 揺らぎの半透明は泡だけにかけ、数字は不透明のままにする（#81）。
                // 割れている間は下のフェードだけにして、今までと同じ消え方にする
                .opacity(bubble.isPopping ? 1 : bubble.alpha)
            
            // 安定した数字表示（回転やオフセットの影響を受けない）
            if bubble.type == .numbered, let number = bubble.number {
                Text("\(number)")
                    .font(.system(size: bubble.radius * 0.4, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .shadow(color: .black, radius: 1, x: 1, y: 1)
            }
        }
        .scaleEffect(bubble.isPopping ? (1.2 - bubble.popAnimationProgress * 1.2) : 1)
        .opacity(bubble.isPopping ? (1.0 - bubble.popAnimationProgress * bubble.popAnimationProgress) : 1)
        .blur(radius: bubble.isPopping ? bubble.popAnimationProgress * 3 : 0)
        // 縮みは泡の中心を基準にしたいので、position は scaleEffect の後に付ける（#99）
        .position(bubble.position)
        .animation(.easeOut(duration: 0.3), value: bubble.isPopping)
        // animationPhase は毎フレーム変わる値なので、ここに repeatForever の .animation を付けない。
        // 毎フレーム・泡ごとに終わらないアニメーションが積み上がり、描画が遅くなる（#93 の計測で、Simulator・Debug で 1 分後に約 3fps）。
        // ゆらぎは animationPhase から毎フレーム計算しているので、アニメーション指定は要らない。
        .accessibilityElement()
        .accessibilityLabel(bubble.type == .numbered
            ? String(format: NSLocalizedString("accessibility_bubble_numbered", comment: "Numbered bubble accessibility label"), bubble.number ?? 0)
            : NSLocalizedString("accessibility_bubble_normal", comment: "Bubble accessibility label"))
        .accessibilityHint(NSLocalizedString("accessibility_bubble_hint", comment: "Bubble tap hint"))
        .accessibilityAddTraits(.isButton)
    }
}
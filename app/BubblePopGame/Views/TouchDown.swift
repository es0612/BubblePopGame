//
//  TouchDown.swift
//  BubblePopGame
//
//  #94 (a): 泡を、指を離したときでなく、指を置いた瞬間に割る。
//  - 泡は動いているので、離すまで待つと指の下から外れて空振りになることがある
//  - 1 本目の指を置いたまま 2 本目が触れると、ジェスチャは cancel され onEnded が呼ばれない。
//    置いた瞬間に割れば、cancel の前に割れる
//

import SwiftUI

/// 指を置いた瞬間に 1 回だけ割るための判定
enum TouchDown {
    /// ジェスチャの「指を置いた位置」が「なし → あり」に変わったときだけ、その位置を返す
    static func popLocation(from old: CGPoint?, to new: CGPoint?) -> CGPoint? {
        guard old == nil, let new else { return nil }
        return new
    }
}

/// 画面に指を置いた瞬間に、その位置を 1 回だけ渡す
///
/// 置いた位置は `@GestureState` に持つ。終わったときも cancel されたときも自動で nil に戻るので、
/// `@State` のフラグと違い、cancel の後に「割った印」が残って次のタップが効かなくなることがない。
struct PopOnTouchDown: ViewModifier {
    let onTouchDown: (CGPoint) -> Void
    @GestureState private var touchDownLocation: CGPoint?

    func body(content: Content) -> some View {
        content
            .simultaneousGesture(
                DragGesture(minimumDistance: 0)
                    .updating($touchDownLocation) { value, state, _ in
                        if state == nil {
                            state = value.startLocation
                        }
                    }
            )
            .onChange(of: touchDownLocation) { old, new in
                if let location = TouchDown.popLocation(from: old, to: new) {
                    onTouchDown(location)
                }
            }
    }
}

extension View {
    /// 指を置いた瞬間に、その位置（この View の座標）で 1 回だけ呼ぶ（#94）
    func onTouchDown(perform action: @escaping (CGPoint) -> Void) -> some View {
        modifier(PopOnTouchDown(onTouchDown: action))
    }
}

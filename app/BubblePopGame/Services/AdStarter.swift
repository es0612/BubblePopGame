//
//  AdStarter.swift
//  BubblePopGame
//
//  #107: SDK の start（広告の読み込みの準備）を、最初にバナーを出すときに 1 回だけ行う。
//  起動時に start すると、アプリをホストにしたユニットテストのたびに広告の初期化が走る
//  （#92 の AVAudioEngine と同じ種類の不安定さ）ため。
//  ただし SDK は start を呼ばなくても、起動時にアプリ ID を確かめる処理だけは走らせる
//  （2026-12-01 に確認。通信まで走るかは未確認）。
//

import GoogleMobileAds

@MainActor
final class AdStarter {
    /// アプリで使う 1 つ。子ども向けの設定を入れてから start する
    static let shared = AdStarter {
        AdConfiguration.applyChildSafeSettings(to: MobileAds.shared.requestConfiguration)
        MobileAds.shared.start(completionHandler: nil)
    }

    private let start: () -> Void
    private(set) var hasStarted = false

    init(start: @escaping () -> Void) {
        self.start = start
    }

    func startIfNeeded() {
        guard !hasStarted else { return }
        hasStarted = true
        start()
    }
}

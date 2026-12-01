//
//  AdStarter.swift
//  BubblePopGame
//
//  #107: SDK の start を、最初にバナーを出すときに 1 回だけ行う。
//  起動時に start すると、アプリをホストにしたユニットテストのたびに
//  SDK の初期化と通信が走る（#92 の AVAudioEngine と同じ種類の不安定さ）ため。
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

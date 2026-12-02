//
//  AdStarter.swift
//  BubblePopGame
//
//  #107: 最初にバナーを出すときに、次の順で進める。読み込めたら以後は呼ばず、だめなら次に開いたとき最初からやり直す。
//    1. 規制の判定（#115）。規制ありなら、ここで終わる（UMP にも問い合わせない）。判定できないときは 2 へ進む
//    2. UMP（EEA の同意管理）に「同意年齢未満」のタグを付けて問い合わせる。同意画面は出さない
//       （子ども向けアプリなので全員にタグを付ける。2026-12-01 の PO の回答）
//    3. 広告を読み込んでよい（canRequestAds）なら、子ども向けの設定を入れて広告を start する
//  1 と 2 が 10 秒のうちに終わらなければ打ち切って「読み込めない」にする（#114。オフラインで UMP の完了が来ないとき）。
//  起動時に行うと、アプリをホストにしたユニットテストのたびに UMP の通信と広告の初期化が走る
//  （#92 の AVAudioEngine と同じ種類の不安定さ）ため、最初のバナーまで遅らせている。
//  ただし広告 SDK は start を呼ばなくても、起動時にアプリ ID を確かめる処理だけは走らせる
//  （2026-12-01 に確認。通信まで走るかは未確認）。
//

import GoogleMobileAds
import UserMessagingPlatform

@MainActor
final class AdStarter {
    /// 完了で「広告を読み込んでよいか」を返す start
    typealias Start = (@escaping (Bool) -> Void) -> Void

    /// アプリで使う 1 つ。本物の UMP と広告 SDK をつなぐ
    static let shared = AdStarter(start: makeStart(
        checkRegulation: { done in RegulatoryCheck.current(completion: done) },
        requestConsent: { underAge, done in
            let parameters = RequestParameters()
            parameters.isTaggedForUnderAgeOfConsent = underAge
            let callback = MainActorCallback(done)
            ConsentInformation.shared.requestConsentInfoUpdate(with: parameters) { error in
                // UMP は「すべてメインスレッドで呼ぶ」決まり（UMPConsentInformation.h）なので、
                // canRequestAds もメインに移ってから読む
                let failed = error != nil
                Task { @MainActor in
                    callback.call(!failed && ConsentInformation.shared.canRequestAds)
                }
            }
        },
        startAds: {
            AdConfiguration.applyChildSafeSettings(to: MobileAds.shared.requestConfiguration)
            MobileAds.shared.start(completionHandler: nil)
        },
        scheduleTimeout: { seconds, fire in
            DispatchQueue.main.asyncAfter(deadline: .now() + seconds) {
                MainActor.assumeIsolated { fire() }
            }
        }
    ))

    /// 判定と UMP の両方をまとめて打ち切る秒数（#114）
    static let startTimeout: TimeInterval = 10

    /// 規制の判定 → UMP の問い合わせ（同意年齢未満のタグ付き）→ 読み込めるなら広告の start、の順に組み立てる。
    /// 打ち切り・判定・UMP のうち、最初に結果を出したものだけが完了を呼ぶ。後から届いたものは何もしない
    static func makeStart(
        checkRegulation: @escaping (_ done: @escaping (RegulatoryStatus) -> Void) -> Void,
        requestConsent: @escaping (_ underAge: Bool, _ done: @escaping (Bool) -> Void) -> Void,
        startAds: @escaping () -> Void,
        scheduleTimeout: @escaping (_ seconds: TimeInterval, _ fire: @escaping () -> Void) -> Void
    ) -> Start {
        { done in
            var finished = false
            func finish(_ allowed: Bool) {
                guard !finished else { return }
                finished = true
                done(allowed)
            }
            scheduleTimeout(startTimeout) { finish(false) }
            checkRegulation { status in
                guard !finished else { return }
                if status.blocksAds {
                    finish(false)
                    return
                }
                requestConsent(true) { allowed in
                    guard !finished else { return }
                    if allowed { startAds() }
                    finish(allowed)
                }
            }
        }
    }

    private enum State {
        case idle
        case running
        case finished
    }

    private let start: Start
    private var state = State.idle
    private var waiters: [(Bool) -> Void] = []

    init(start: @escaping Start) {
        self.start = start
    }

    /// 1 回目は start を走らせる。実行中に来た呼び出しは、その結果を待って同じ値を受け取る。
    /// 読み込めた後は、すぐ true を返す。読み込めなかったら、次の呼び出しで問い合わせ直す
    func startIfNeeded(completion: @escaping (Bool) -> Void) {
        switch state {
        case .finished:
            completion(true)
        case .running:
            waiters.append(completion)
        case .idle:
            state = .running
            waiters.append(completion)
            start { [weak self] allowed in
                guard let self else { return }
                self.state = allowed ? .finished : .idle
                let pending = self.waiters
                self.waiters = []
                pending.forEach { $0(allowed) }
            }
        }
    }
}

/// UMP の完了（メインとは限らないスレッド）から、メインアクターの完了へ渡すための箱。
/// 中身はメインアクターでだけ呼ぶので @unchecked Sendable にしている
private struct MainActorCallback: @unchecked Sendable {
    private let body: (Bool) -> Void
    init(_ body: @escaping (Bool) -> Void) { self.body = body }
    @MainActor func call(_ value: Bool) { body(value) }
}

//
//  RelaxModeTests.swift
//  BubblePopGameTests
//
//  #93: 時間で終わらず、記録も残さず、終わりの音も震えもない「のんびり」の遊び方。
//  のんびりかどうかは GameViewModel だけが持ち、永続の GameSettings には書かない。
//

import Testing
import SwiftData
import SwiftUI
@testable import BubblePopGame

@MainActor
@Suite("のんびりモード (#93)")
struct RelaxModeTests {

    struct Fixture {
        let vm: GameViewModel
        let audio: SpyAudioService
        let effect: SpyEffectService
        let bubble: SpyBubbleService
        let scores: ScoreRepositoryImpl
        let stats: StatisticsRepositoryImpl
    }

    static let size = CGSize(width: 400, height: 800)

    static func make(
        gameMode: String = "normal",
        gameTime: Double = 30,
        bounds: CGRect? = CGRect(x: 0, y: 0, width: 400, height: 800)
    ) throws -> Fixture {
        let schema = Schema([GameScore.self, GameStatistics.self, GameSettings.self])
        let container = try ModelContainer(
            for: schema,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let settings = GameSettings()
        settings.gameMode = gameMode
        settings.gameTime = gameTime
        // 鳴らない・震えないことを、設定が ON のまま確かめる
        settings.soundEnabled = true
        settings.vibrationEnabled = true
        settings.bgmEnabled = true
        let audio = SpyAudioService()
        let effect = SpyEffectService()
        let bubble = SpyBubbleService(screenBounds: .zero)
        let scores = ScoreRepositoryImpl(modelContainer: container)
        let stats = StatisticsRepositoryImpl(modelContainer: container)
        let vm = GameViewModel(
            bubbleService: bubble,
            audioService: audio,
            effectService: effect,
            deviceService: FakeDeviceService(),
            performanceService: FakePerformanceService(),
            scoreRepository: scores,
            settingsRepository: SettingsRepositoryImpl(modelContainer: container),
            statisticsRepository: stats,
            gameSettings: settings
        )
        if let bounds {
            vm.updateScreenBounds(bounds.size)
        }
        return Fixture(vm: vm, audio: audio, effect: effect, bubble: bubble, scores: scores, stats: stats)
    }

    /// 時計を n 回（1 回 = 0.1 秒）進める。5 分ぶんは 3,000 回
    static func tick(_ vm: GameViewModel, _ n: Int) {
        for _ in 0..<n { vm.updateGameTimer() }
    }

    /// 割れている途中でない最初の泡の位置を押す
    static func popOne(_ vm: GameViewModel) {
        let target = vm.bubbles.first { !$0.isPopping }!
        vm.handleBubbleTap(at: target.position)
    }

    @Test("のんびりは 5 分たっても終わらず、残り時間も減らない")
    func relaxDoesNotEndByTime() throws {
        let f = try Self.make()
        f.vm.startRelaxGame()
        Self.tick(f.vm, 3_000)
        #expect(f.vm.gameState == .playing)
        #expect(f.vm.timeRemaining == 30)
        #expect(f.vm.isRelaxMode)
        f.vm.pauseGame()
    }

    @Test("チャレンジは時間で終わり、記録が 1 件残る")
    func challengeEndsByTime() throws {
        let f = try Self.make()
        f.vm.startChallengeGame()
        Self.tick(f.vm, 310)
        #expect(f.vm.gameState == .gameOver)
        #expect(try f.scores.fetchHighScores(limit: 10).count == 1)
        f.vm.endGame()
    }

    @Test("のんびりで泡のない所を押しても何も起きない")
    func missTapDoesNothing() throws {
        let f = try Self.make()
        f.vm.startRelaxGame()
        for _ in 0..<10 { f.vm.handleBubbleTap(at: CGPoint(x: -500, y: -500)) }
        Self.tick(f.vm, 3_000)
        #expect(f.vm.gameState == .playing)
        #expect(f.vm.bubblesPopped == 0)
        #expect(f.vm.timeRemaining == 30)
        #expect(f.vm.timePenalty == 0)
        f.vm.pauseGame()
    }

    @Test("のんびりを終えても記録・統計・終わりの音・震えはない")
    func relaxEndSavesNothing() throws {
        let f = try Self.make()
        f.vm.startRelaxGame()
        Self.popOne(f.vm)
        f.vm.pauseGame()
        f.vm.endGame()
        #expect(f.vm.gameState == .gameOver)
        #expect(try f.scores.fetchHighScores(limit: 10).count == 0)
        let stats = try f.stats.fetchStatistics()
        #expect(stats == nil || stats?.totalGamesPlayed == 0)
        #expect(!f.audio.playedSFX.contains("game_over"))
        #expect(f.effect.errorFeedbackCount == 0)
        #expect(f.audio.fadeOutCount == 1)
        #expect(f.vm.bubblesPopped == 1)
    }

    @Test("設定が数字順でも、のんびりは普通の泡で罰もない")
    func relaxIgnoresNumberedSetting() throws {
        let f = try Self.make(gameMode: "numbered")
        f.vm.startRelaxGame()
        for _ in 0..<3 { Self.popOne(f.vm) }
        #expect(f.vm.gameSettings.gameMode == "numbered")
        #expect(f.vm.effectiveGameMode == "relax")
        #expect(f.vm.bubbles.allSatisfy { $0.type == .normal })
        #expect(f.vm.timePenalty == 0)
        #expect(f.vm.timeRemaining == 30)
        f.vm.pauseGame()
    }

    @Test("もう一度（startGame）は同じ のんびり で始まる")
    func playAgainStaysRelax() throws {
        let f = try Self.make()
        f.vm.startRelaxGame()
        f.vm.endGame()
        f.vm.startGame()
        Self.tick(f.vm, 3_000)
        #expect(f.vm.isRelaxMode)
        #expect(f.vm.gameState == .playing)
        #expect(f.vm.bubblesPopped == 0)
        f.vm.pauseGame()
    }

    @Test("のんびりの後のチャレンジは時間で終わり、記録と音・震えが出る")
    func challengeAfterRelaxEndsAndSaves() throws {
        let f = try Self.make()
        f.vm.startRelaxGame()
        f.vm.endGame()
        f.vm.gameState = .menu
        f.vm.startChallengeGame()
        Self.tick(f.vm, 310)
        #expect(f.vm.gameState == .gameOver)
        #expect(try f.scores.fetchHighScores(limit: 10).count == 1)
        #expect(f.audio.playedSFX.contains("game_over"))
        #expect(f.effect.errorFeedbackCount == 1)
        f.vm.endGame()
    }

    @Test("チャレンジの後ののんびりは終わらず、記録も増えない")
    func relaxAfterChallengeDoesNotEnd() throws {
        let f = try Self.make()
        f.vm.startChallengeGame()
        Self.tick(f.vm, 310)
        f.vm.gameState = .menu
        f.vm.startRelaxGame()
        Self.tick(f.vm, 3_000)
        #expect(f.vm.gameState == .playing)
        #expect(f.vm.timeRemaining == 30)
        #expect(try f.scores.fetchHighScores(limit: 10).count == 1)
        f.vm.pauseGame()
    }

    @Test("泡の速さの下限は、どの遊び方でも 12 が渡される")
    func minimumSpeedIsSetInEveryMode() throws {
        let f = try Self.make()
        f.vm.startRelaxGame()
        let relax = f.bubble.lastMinimumSpeed
        f.vm.endGame()
        f.vm.gameState = .menu
        f.vm.startChallengeGame()
        let challenge = f.bubble.lastMinimumSpeed
        f.vm.endGame()
        #expect(relax == 12)
        #expect(challenge == 12)

        // 数字順のチャレンジ
        let n = try Self.make(gameMode: "numbered")
        n.vm.startChallengeGame()
        let numbered = n.bubble.lastMinimumSpeed
        n.vm.endGame()
        #expect(numbered == 12)

        // 2 周目: チャレンジ → のんびり
        let g = try Self.make()
        g.vm.startChallengeGame()
        g.vm.endGame()
        g.vm.gameState = .menu
        g.vm.startRelaxGame()
        let afterChallenge = g.bubble.lastMinimumSpeed
        g.vm.endGame()
        #expect(afterChallenge == 12)
    }

    @Test("チャレンジでも、60 秒ぶん動かして泡が止まらない（ViewModel が渡した下限が実物に届く）")
    func challengeBubblesKeepMovingFor60Seconds() throws {
        let f = try Self.make()
        f.vm.startChallengeGame()
        var bubbles = f.vm.bubbles
        bubbles[0].velocity = .zero
        for _ in 0..<3_600 { f.bubble.updateBubbles(&bubbles) }
        f.vm.endGame()
        #expect(bubbles.allSatisfy { $0.isPopping || hypot($0.velocity.dx, $0.velocity.dy) >= 11.999 })
    }

    @Test("ポーズして戻してものんびりのまま")
    func pauseResumeKeepsRelax() throws {
        let f = try Self.make()
        f.vm.startRelaxGame()
        f.vm.pauseGame()
        f.vm.resumeGame()
        Self.tick(f.vm, 3_000)
        #expect(f.vm.gameState == .playing)
        #expect(f.vm.isRelaxMode)
        f.vm.pauseGame()
    }

    @Test("画面サイズ待ちで保留された開始も のんびり のまま")
    func pendingStartKeepsRelax() throws {
        let f = try Self.make(bounds: nil)
        f.vm.startRelaxGame()
        let before = f.vm.gameState
        f.vm.updateScreenBounds(Self.size)
        Self.tick(f.vm, 3_000)
        #expect(before != .playing)
        #expect(f.vm.gameState == .playing)
        #expect(f.vm.isRelaxMode)
        #expect(f.vm.bubbles.count == 20)
        f.vm.pauseGame()
    }

    @Test("のんびりで割ると、割った分の泡が補充されて数が保たれる")
    func popRefillsKeepBubbleCount() async throws {
        let f = try Self.make()
        f.vm.startRelaxGame()
        let n = f.vm.bubbles.count
        Self.tick(f.vm, 3_000)
        Self.popOne(f.vm)
        try await Task.sleep(for: .milliseconds(600))
        #expect(f.vm.bubbles.count == n)
        #expect(f.vm.bubblesPopped == 1)
        f.vm.pauseGame()
    }

    @Test("DEBUG の遊び方 override が relax でも、チャレンジ開始が のんびり になる")
    func debugOverrideRelaxWins() throws {
        let f = try Self.make()
        f.vm.debugGameModeOverride = "relax"
        f.vm.startChallengeGame()
        Self.tick(f.vm, 3_000)
        #expect(f.vm.isRelaxMode)
        #expect(f.vm.gameState == .playing)
        f.vm.pauseGame()
    }

    @Test("のんびりボタンは DEBUG の遊び方 override より強い")
    func relaxButtonBeatsDebugOverride() throws {
        let f = try Self.make()
        f.vm.debugGameModeOverride = "numbered"
        f.vm.startRelaxGame()
        #expect(f.vm.effectiveGameMode == "relax")
        f.vm.pauseGame()
    }

    @Test("チャレンジの秒数は設定と DEBUG override に従う")
    func challengeSecondsFollowsSettings() throws {
        let f = try Self.make(gameTime: 60)
        let fromSettings = f.vm.challengeSeconds
        f.vm.debugGameTimeOverride = 45
        let fromOverride = f.vm.challengeSeconds
        #expect(fromSettings == 60)
        #expect(fromOverride == 45)
    }

    @Test("relax は --game-mode で受け付ける遊び方")
    func relaxIsAValidDebugGameMode() {
        #expect(GameMode(rawValue: "relax") == .relax)
    }

    // MARK: - 二重開始（更新とタイマーが 1 本だけ）
    // 実時間を使うので「上限だけ」を見る。1 本なら 60 回/秒・0.1 秒ずつ、2 本なら約 2 倍になる。

    @Test("2 回続けて始めても、泡の更新は 1 秒 60 回を大きく超えない")
    func doubleStartKeepsOneGameLoop() async throws {
        let f = try Self.make()
        f.vm.startRelaxGame()
        f.vm.startRelaxGame()
        let before = f.bubble.updateBubblesCallCount
        let start = ContinuousClock.now
        try await Task.sleep(for: .seconds(1))
        let elapsed = (ContinuousClock.now - start) / .seconds(1)
        let perSecond = Double(f.bubble.updateBubblesCallCount - before) / elapsed
        f.vm.pauseGame()
        #expect(perSecond <= 80)
    }

    @Test("チャレンジを 2 回続けて始めても、残り時間は実時間の 1.5 倍を超えて減らない")
    func doubleStartKeepsOneGameTimer() async throws {
        let f = try Self.make(gameTime: 60)
        f.vm.startChallengeGame()
        f.vm.startChallengeGame()
        let before = f.vm.timeRemaining
        let start = ContinuousClock.now
        try await Task.sleep(for: .seconds(1))
        let elapsed = (ContinuousClock.now - start) / .seconds(1)
        let used = before - f.vm.timeRemaining
        f.vm.pauseGame()
        #expect(used <= elapsed * 1.5)
    }
}

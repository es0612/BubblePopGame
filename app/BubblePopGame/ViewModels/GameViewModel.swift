//
//  GameViewModel.swift
//  BubblePopGame
//
//  Created on 2025/07/19
//

import Foundation
import SwiftUI
import QuartzCore
import os

@Observable
@MainActor
class GameViewModel {
    var gameState: GameState = .menu
    var score: Int = 0
    var timeRemaining: Double = 30.0
    var bubbles: [Bubble] = []
    var screenBounds: CGRect = .zero
    var bubblesPopped: Int = 0
    var currentStreak: Int = 0
    var bestStreak: Int = 0
    
    // 正確率計算用カウンター
    var totalTaps: Int = 0
    var successfulTaps: Int = 0
    
    // 数字順ゲームモード専用
    var nextExpectedNumber: Int = 1
    var numberedBubblesCount: Int = 5
    var timePenalty: Double = 0.0
    
    // 動的難易度システム
    var currentLevel: Int = 1
    var levelStartTime: Double = 0.0
    var currentNumberSet: [Int] = []
    var currentNumberIndex: Int = 0
    var perfectChain: Int = 0
    var speedBonus: Double = 1.0
    var lastCorrectTime: Date?
    
    // Services
    private let bubbleService: BubbleService
    let audioService: AudioService
    private let effectService: EffectService
    private let deviceService: DeviceService
    private let performanceService: PerformanceService
    
    // Repositories
    let scoreRepository: ScoreRepository
    private let settingsRepository: SettingsRepository
    private let statisticsRepository: StatisticsRepository
    
    // ゲームループ
    private nonisolated(unsafe) var displayLink: CADisplayLink?
    private nonisolated(unsafe) var gameTimer: Timer?
    var gameSettings: GameSettings

    #if DEBUG
    /// デバッグ起動引数による override（Issue #13）。nil なら gameSettings の値を使う。
    /// 永続化された gameSettings を書き換えず（autosave で残ってしまうため）、実効値だけを差し替える。
    var debugGameTimeOverride: Double?
    var debugGameModeOverride: String?
    /// App Store スクショ撮影用のプレイ途中の状態（Issue #78）。startGame() の最後に適用する。
    /// 起動直後の startGame() は screenBounds 待ちで保留され、再開時に値をリセットするため、最後に上書きする。
    var debugScreenshotSnapshot: ScreenshotGameSnapshot?
    #endif

    /// 実効ゲーム制限時間。DEBUG override があればそれを優先（テスト容易性のため internal）。
    /// Release では gameSettings.gameTime に collapse する。
    var effectiveGameTime: Double {
        #if DEBUG
        return debugGameTimeOverride ?? gameSettings.gameTime
        #else
        return gameSettings.gameTime
        #endif
    }

    /// 実際に遊んだ秒数（#101）。難しさのレベル・リザルトのプレイ時間・記録の gameDuration はこれを使う。
    /// 数字モードのまちがいのペナルティは timeRemaining を減らすが、遊んだ時間ではないので引く。
    var actualPlaySeconds: Double {
        max(0, effectiveGameTime - timeRemaining - timePenalty)
    }

    /// リザルト表示用の経過プレイ秒数（整数秒）。
    /// seconds_format = "%d秒" に Double を渡すと 0 になるバグ(#37)を、Int で返して防ぐ。
    var elapsedPlaySeconds: Int {
        Int(actualPlaySeconds.rounded())
    }

    /// パーフェクトチェーンで数字の泡の得点に掛かる倍率（#69）。
    /// スコア計算と HUD の「×1.15」表示の両方がこの値を使い、表示と実際の倍率がずれないようにする。
    var perfectChainBonusMultiplier: Double {
        guard gameSettings.perfectChainEnabled else { return 1.0 }
        return 1.0 + Double(perfectChain) * gameSettings.perfectChainMultiplier
    }

    /// 実効ゲームモード。DEBUG override があればそれを優先（テスト容易性のため internal）。
    /// のんびりのセッション中は、設定や DEBUG override より先に "relax" を返す。
    /// この判定は #if DEBUG の外に置く（中に置くと Release で効かず、30 秒のゲームになる）。
    var effectiveGameMode: String {
        if isRelaxSession { return GameMode.relax.rawValue }
        #if DEBUG
        return debugGameModeOverride ?? gameSettings.gameMode
        #else
        return gameSettings.gameMode
        #endif
    }

    /// 今のセッションがのんびりか（#93）。永続の GameSettings には書かない（autosave で残るため）。
    /// startRelaxGame / startChallengeGame だけが変える。startGame() は変えないので、
    /// 「もう一度」や画面サイズ待ちの再開は同じ遊び方で始まる。
    private(set) var isRelaxSession = false

    /// のんびりの出し分けは、全部これを読む
    var isRelaxMode: Bool { effectiveGameMode == GameMode.relax.rawValue }

    /// 数字順の出し分け（HUD など）は、これを読む。DEBUG override を反映し、のんびりの間は false（#145）
    var isNumberedMode: Bool { effectiveGameMode == "numbered" }

    /// チャレンジの制限時間（秒）。メニューのボタン表示用
    var challengeSeconds: Int { Int(effectiveGameTime) }

    /// どの遊び方でも泡が止まらないための、泡の速さの下限（点/秒）
    static let minimumBubbleSpeed: Double = 12.0

    /// ノーマルの連続ボーナス: この個数目の連続から、1 個につき normalStreakBonus 点を足す（#69）
    static let normalStreakBonusThreshold = 5
    static let normalStreakBonus = 1

    // タッチ応答性監視
    private var lastTouchTime: CFTimeInterval = 0
    private var touchResponseTimes: [CFTimeInterval] = []
    private let maxResponseTimeHistory = 10

    // 画面サイズ未供給で startGame() された場合の保留フラグ（Issue #23）。
    // サイズ到達時に updateScreenBounds から自動開始し、永久デッドロックを防ぐ。
    private var pendingStart = false

    // 割れた泡の 0.3 秒後の後片付け用（#69）。
    // ポーズ中に割れた泡の補充は再開まで保留する。
    private var pendingPopRefills = 0
    // 泡の集合を作り直した回数。作り直す前に割った泡の補充は、作り直しで不要になるので足さない。
    private var bubbleSetGeneration = 0

    // 起動診断ログ。Release/TestFlight でも os_log として記録され Console.app で確認できる
    // （debugLog は #if DEBUG で TestFlight では無効なため、原因切り分けには OSLog を使う）。
    private let startLogger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "BubblePopGame", category: "GameStart")

    init(bubbleService: BubbleService,
         audioService: AudioService,
         effectService: EffectService,
         deviceService: DeviceService,
         performanceService: PerformanceService,
         scoreRepository: ScoreRepository,
         settingsRepository: SettingsRepository,
         statisticsRepository: StatisticsRepository,
         gameSettings: GameSettings? = nil) {
        self.bubbleService = bubbleService
        self.audioService = audioService
        self.effectService = effectService
        self.deviceService = deviceService
        self.performanceService = performanceService
        self.scoreRepository = scoreRepository
        self.settingsRepository = settingsRepository
        self.statisticsRepository = statisticsRepository
        self.gameSettings = gameSettings ?? GameSettings()
    }
    
    func updateScreenBounds(_ size: CGSize) {
        updateScreenBounds(CGRect(origin: .zero, size: size))
    }

    func updateScreenBounds(_ bounds: CGRect) {
        // 遷移中の geometry 取りこぼし（.zero/不正サイズ）で有効値を上書きしない（Issue #23）。
        guard bounds.width > 0, bounds.height > 0 else { return }
        screenBounds = bounds
        bubbleService.updateScreenBounds(bounds)

        // サイズ未供給で保留されていた開始要求があれば、ここで自動開始（Issue #23）。
        if pendingStart {
            pendingStart = false
            startGame()
        }
    }
    
    // パフォーマンス最適化メソッド。
    // 負荷に応じてバブル数を目標値へ「削減」「補充」の双方向に調整する（Issue #8）。
    // 数字モードはバブル集合が 1..N のルール依存のため対象外（補充で .normal を足すと
    // 数字シーケンスが壊れるため）。
    func optimizePerformance() {
        guard effectiveGameMode != "numbered" else { return }

        let adjustment = performanceService.getPerformanceAdjustment()
        let optimalBubbleCount = Int(Double(gameSettings.bubbleCount) * adjustment)
        let deviceOptimalCount = deviceService.adaptBubbleCount(for: gameSettings)

        // より制限の厳しい方を採用（finalBubbleCount <= gameSettings.bubbleCount）
        let finalBubbleCount = min(optimalBubbleCount, deviceOptimalCount)

        if bubbles.count > finalBubbleCount {
            // 負荷が高い → 余剰を削除
            let excess = bubbles.count - finalBubbleCount
            bubbles.removeLast(excess)
        } else if bubbles.count < finalBubbleCount {
            // 負荷が回復 → 目標数まで補充（Issue #8: 回復ロジック）
            let deficit = finalBubbleCount - bubbles.count
            for _ in 0..<deficit {
                addRandomBubble()
            }
        }
        // bubbles.count == finalBubbleCount: 定常状態は no-op（毎秒のちらつき防止）
    }
    
    func setupParticleEffectViewModel(_ viewModel: ParticleEffectViewModel) {
        // 具象型へのダウンキャストを避け、protocol 経由で注入（Issue #20 / DI 改善）。
        effectService.setParticleEffectViewModel(viewModel)
    }
    
    /// のんびりで始める（#93）
    func startRelaxGame() {
        isRelaxSession = true
        startGame()
    }

    /// チャレンジ（時間あり・記録あり）で始める（#93）
    func startChallengeGame() {
        isRelaxSession = false
        startGame()
    }

    func startGame() {
        startLogger.notice("startGame entry: screenBounds=\(self.screenBounds.debugDescription, privacy: .public), gameState=\(String(describing: self.gameState), privacy: .public)")
        // screenBounds 未設定（View マウント前/遷移中の取りこぼし）の場合は開始を保留し、
        // updateScreenBounds でサイズ到達時に自動開始する（Issue #23: 永久デッドロック防止）。
        // PR #10 のガード意図（.zero でバブル生成しない）は維持。
        guard screenBounds != .zero else {
            pendingStart = true
            startLogger.notice("startGame deferred: screenBounds is .zero (pendingStart=true)")
            return
        }
        pendingStart = false
        pendingPopRefills = 0

        gameState = .playing
        startLogger.notice("startGame: gameState -> .playing")
        score = 0
        timeRemaining = effectiveGameTime
        bubblesPopped = 0
        currentStreak = 0
        bestStreak = 0
        
        // 正確率計算用カウンターをリセット
        totalTaps = 0
        successfulTaps = 0
        // ペナルティはモードによらず毎回 0 に戻す（数字モードの値をノーマルモードに持ち越さない。#101）
        timePenalty = 0.0
        
        // 数字順ゲームモード初期化
        if effectiveGameMode == "numbered" {
            // 動的難易度システム初期化
            currentLevel = 1
            levelStartTime = 0.0
            currentNumberSet = generateRandomNumberSet(for: 1)
            currentNumberIndex = 0
            nextExpectedNumber = currentNumberSet[0]
            
            // 設定に基づいてボーナス初期化
            perfectChain = gameSettings.perfectChainEnabled ? 0 : 0
            speedBonus = gameSettings.speedBonusEnabled ? 1.0 : 1.0
            lastCorrectTime = nil
        }
        
        // シャボン玉生成
        generateBubbles()
        
        // ゲームループ開始
        startGameLoop()
        
        // タイマー開始
        startGameTimer()
        
        // BGM再生（設定に基づいて）
        if gameSettings.bgmEnabled && gameSettings.bgmTrack != "off" {
            audioService.playBGMTrack(gameSettings.bgmTrack, loop: true)
        }
        
        // パフォーマンス監視開始
        performanceService.startMonitoring()

        #if DEBUG
        if let snapshot = debugScreenshotSnapshot {
            score = snapshot.score
            bubblesPopped = snapshot.bubblesPopped
            currentStreak = snapshot.currentStreak
            bestStreak = snapshot.bestStreak
            totalTaps = snapshot.totalTaps
            successfulTaps = snapshot.successfulTaps
            timeRemaining = snapshot.timeRemaining
        }
        #endif
    }
    
    func pauseGame() {
        guard gameState == .playing else { return }
        gameState = .paused
        stopGameLoop()
        stopGameTimer()
    }
    
    func resumeGame() {
        guard gameState == .paused else { return }
        gameState = .playing
        // ポーズ中に割れた泡の補充（#69）
        for _ in 0..<pendingPopRefills {
            addRandomBubble()
        }
        pendingPopRefills = 0
        startGameLoop()
        startGameTimer()
    }
    
    /// メニューに戻ったときに BGM を鳴らし直す（ContentView の onChange から呼ぶ）
    func resumeBGMOnMenuReturn() {
        // BGMが有効でトラックが設定されているが現在再生されていない場合に再開
        let settings = gameSettings

        // ゲームオーバー直後のフェードアウト中は isPlaying が true のままで、フェードの最後に止まってしまう。
        // playBGMTrack がフェードを止めてから鳴らし直す（#125）
        if settings.bgmEnabled && settings.bgmTrack != "off" && audioService.isFadingOut {
            debugLog("🎵 メニュー復帰時にフェードを止めてBGMを再生: \(settings.bgmTrack)")
            audioService.playBGMTrack(settings.bgmTrack, loop: true)
        } else if settings.bgmEnabled &&
           settings.bgmTrack != "off" &&
           !audioService.isPlaying &&
           !audioService.isPaused {

            debugLog("🎵 メニュー復帰時にBGMを自動再開: \(settings.bgmTrack)")
            audioService.playBGMTrack(settings.bgmTrack, loop: true)
        } else if settings.bgmEnabled &&
                  settings.bgmTrack != "off" &&
                  audioService.isPaused {

            debugLog("🎵 メニュー復帰時にBGMを再開（ポーズ解除）")
            audioService.resumeBGM()
        }
    }

    func endGame() {
        gameState = .gameOver
        stopGameLoop()
        stopGameTimer()
        audioService.fadeOutBGM(duration: 1.0)

        // のんびりは、終わりの音・震え・記録を残さない（#93）
        if isRelaxMode {
            performanceService.stopMonitoring()
            return
        }
        
        // ゲームオーバー音とフィードバック
        if gameSettings.soundEnabled {
            audioService.playSFX(name: "game_over")
        }
        if gameSettings.vibrationEnabled {
            // 時間が来ただけで失敗ではないので、「エラー」ではなく「成功」の震えにする（#87）
            effectService.triggerSuccessFeedback()
        }
        
        // スコア保存
        saveScore()
        
        // パフォーマンス監視停止
        performanceService.stopMonitoring()
    }
    
    func handleBubbleTap(at location: CGPoint) {
        guard gameState == .playing else { return }
        
        // タッチ応答性監視開始
        let touchStartTime = CACurrentMediaTime()
        
        let hitBubbleIndex = bubbleService.checkCollisionIndex(at: location, in: bubbles)
        
        // 割れている途中（0.3 秒）の泡の上だけをたたいたタッチは、何もしなかった扱いにする（#140）。
        // 総タップ数にも数えず、チェーンも切らない。下に割れていない泡があれば、上の当たり判定で割れる
        if hitBubbleIndex == -1 && isOnPoppingBubble(location) {
            return
        }
        
        // 総タップ数をカウント
        totalTaps += 1
        
        if hitBubbleIndex != -1 {
            var hitBubble = bubbles[hitBubbleIndex]
            
            // 成功タップをカウント
            successfulTaps += 1
            
            // 数字順ゲームモードでの順序チェック
            if effectiveGameMode == "numbered" && hitBubble.type == .numbered {
                if let bubbleNumber = hitBubble.number {
                    if bubbleNumber == nextExpectedNumber {
                        // 正しい順序
                        handleCorrectNumberedBubble(hitBubble, at: hitBubbleIndex)
                        return
                    } else {
                        // 間違った順序（成功タップだが間違った順序なので、successfulTapsを1減らす）
                        successfulTaps -= 1
                        handleIncorrectNumberedBubble(hitBubble)
                        return
                    }
                }
            }
            
            // 通常のバブル処理
            handleNormalBubble(hitBubble, at: hitBubbleIndex)
            
            // タッチ応答性記録
            recordTouchResponseTime(startTime: touchStartTime)
        } else {
            // ノーマルモードは空振りでチェーンを切る（#67）。
            // 数字順モードはチェーンボーナスがスコアに乗るため、ここでは変えない
            if effectiveGameMode != "numbered" {
                currentStreak = 0
            }
            // ミスタップも記録
            recordTouchResponseTime(startTime: touchStartTime)
        }
    }
    
    // MARK: - Private Methods
    
    /// 割れている途中（isPopping）の泡の上か（#140）。当たりの判定は BubbleService.checkCollisionIndex と同じ距離で見る
    private func isOnPoppingBubble(_ point: CGPoint) -> Bool {
        bubbles.contains { bubble in
            guard bubble.isPopping else { return false }
            let dx = point.x - bubble.position.x
            let dy = point.y - bubble.position.y
            return sqrt(dx * dx + dy * dy) <= bubble.radius
        }
    }
    
    private func handleCorrectNumberedBubble(_ bubble: Bubble, at index: Int) {
        // 破裂アニメーション開始
        var hitBubble = bubble
        hitBubble.isPopping = true
        hitBubble.lastTouchTime = Date()
        bubbles[index] = hitBubble
        // 次の advanceToNextNumber() で泡を作り直すことがあるので、割った時点の回数を取っておく（#69）
        let generationAtPop = bubbleSetGeneration
        
        // 統計更新
        bubblesPopped += 1
        currentStreak += 1
        bestStreak = max(bestStreak, currentStreak)
        
        // 新しいスコア計算システム（動的ボーナス適用）
        let earnedScore = calculateScore(for: bubble) * 2 // 数字順ボーナス
        let streakBonus = currentStreak >= 3 ? earnedScore / 2 : 0
        score += earnedScore + streakBonus
        
        // 動的次番号システム
        advanceToNextNumber()
        
        // 動的難易度更新
        updateDynamicDifficulty()
        
        // 成功エフェクトとサウンド
        effectService.createPopEffect(at: bubble.position, color: .green)
        if gameSettings.soundEnabled {
            audioService.playSFX(name: "bubble_pop")
        }
        if gameSettings.vibrationEnabled {
            effectService.triggerSuccessFeedback()
        }
        
        // 破裂アニメーション後に削除
        schedulePopCleanup(for: bubble.id, scheduledIn: generationAtPop)
    }
    
    private func handleIncorrectNumberedBubble(_ bubble: Bubble) {
        // レベルに応じた動的ペナルティ
        let basePenalty = 3.0
        let levelPenalty = Double(currentLevel) * 0.5
        let penalty = basePenalty + levelPenalty
        
        // 遊んだ時間（actualPlaySeconds）から引くのは、実際に減った残り時間の分だけ（#126）
        timePenalty += min(penalty, timeRemaining)
        timeRemaining = max(0, timeRemaining - penalty)
        
        // ボーナスリセット
        currentStreak = 0
        if gameSettings.perfectChainEnabled {
            perfectChain = 0
        }
        if gameSettings.speedBonusEnabled {
            speedBonus = max(1.0, speedBonus - 0.2)
        }
        
        // エラーエフェクトとサウンド
        effectService.createPopEffect(at: bubble.position, color: .red)
        if gameSettings.soundEnabled {
            audioService.playSFX(name: "error_sound")
        }
        if gameSettings.vibrationEnabled {
            effectService.triggerErrorFeedback()
        }
        
        // バブルは削除しない（正しい順序まで残る）
    }
    
    private func handleNormalBubble(_ bubble: Bubble, at index: Int) {
        // 破裂アニメーション開始
        var hitBubble = bubble
        hitBubble.isPopping = true
        hitBubble.lastTouchTime = Date()
        bubbles[index] = hitBubble
        
        // 統計更新
        bubblesPopped += 1
        // 数字モードの連続は、数字の泡を正しい順に割ったときだけ伸ばす（#105）
        if effectiveGameMode != "numbered" {
            currentStreak += 1
            bestStreak = max(bestStreak, currentStreak)
        }
        
        // スコア加算（連続ボーナス付き）。
        // 基本点が 1 点なので「半分」を Int で割ると 0 点になる。ボーナスは点数で決める（#69）。
        // 数字モードの連続は数字の泡のためのものなので、数字のない泡には付けない（#105）
        let hasStreakBonus = effectiveGameMode != "numbered" && currentStreak >= Self.normalStreakBonusThreshold
        score += calculateScore(for: bubble) + (hasStreakBonus ? Self.normalStreakBonus : 0)
        
        // エフェクトとサウンド
        effectService.createPopEffect(at: bubble.position, color: bubble.color)
        if gameSettings.soundEnabled {
            audioService.playSFX(name: "bubble_pop")
        }
        
        // タイプ別の触覚フィードバック
        if gameSettings.vibrationEnabled {
            let feedbackIntensity: UIImpactFeedbackGenerator.FeedbackStyle = 
                bubble.type == .numbered ? .heavy : .light
            effectService.triggerHapticFeedback(intensity: feedbackIntensity)
        }
        
        // 破裂アニメーション後に削除（0.3秒後）
        schedulePopCleanup(for: bubble.id, scheduledIn: bubbleSetGeneration)
    }
    
    /// 破裂アニメーション（0.3 秒）の後に、割れた泡を消して代わりの泡を足す（#69）。
    /// `generation` には割った時点の bubbleSetGeneration を渡す。
    private func schedulePopCleanup(for bubbleID: UUID, scheduledIn generation: Int) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            self?.finishPop(of: bubbleID, scheduledIn: generation)
        }
    }
    
    /// 代わりの泡はプレイ中だけ足す。ポーズ中は再開まで保留し、ゲーム終了後や、
    /// 泡の集合を作り直した後（数字モードのセット完了・新しいゲーム）は足さない。
    private func finishPop(of bubbleID: UUID, scheduledIn generation: Int) {
        bubbles.removeAll { $0.id == bubbleID }
        guard generation == bubbleSetGeneration else { return }
        switch gameState {
        case .playing:
            addRandomBubble()
        case .paused:
            pendingPopRefills += 1
        default:
            break
        }
    }

    private func generateBubbles() {
        bubbleSetGeneration += 1


        // 設定値（バブルサイズ・速度）をサービスへ反映（Issue #17）。
        // ここで毎ゲーム開始時に push することで、設定変更が次ゲームに確実に反映され、
        // プレイ中の addRandomBubble(createBubble) にも効く。
        bubbleService.updateBubbleConfig(
            minRadius: gameSettings.bubbleMinRadius,
            maxRadius: gameSettings.bubbleMaxRadius,
            animationSpeed: gameSettings.animationSpeed
        )
        // 泡の速さの下限は、どの遊び方にも付ける（#93）
        bubbleService.setMinimumSpeed(Self.minimumBubbleSpeed)

        if effectiveGameMode == "numbered" {
            // 動的システム：カスタム数字セットを使用
            bubbles = bubbleService.generateNumberedBubblesWithCustomSet(
                count: gameSettings.bubbleCount,
                screenBounds: screenBounds,
                numberSet: currentNumberSet
            )
        } else {
            bubbles = bubbleService.generateRandomBubbles(
                count: gameSettings.bubbleCount,
                screenBounds: screenBounds
            )
        }
    }
    
    private func addRandomBubble() {
        let newBubble = bubbleService.createBubble(
            at: randomPosition(),
            type: .normal
        )
        bubbles.append(newBubble)
    }
    
    private func randomPosition() -> CGPoint {
        // HUD領域（上部150px）とマージン（60px）を除外した生成領域（BubbleSpawnArea、#85）
        return BubbleSpawnArea.randomPosition(in: screenBounds)
    }
    
    private func calculateScore(for bubble: Bubble) -> Int {
        switch bubble.type {
        case .normal:
            return 1
        case .numbered:
            let baseScore = bubble.number ?? 1
            var bonusMultiplier = 1.0
            
            // スピードボーナス適用（設定で有効な場合のみ）
            if gameSettings.speedBonusEnabled {
                bonusMultiplier *= speedBonus
            }
            
            // パーフェクトチェインボーナス適用（設定で無効なら 1.0）
            bonusMultiplier *= perfectChainBonusMultiplier
            
            return Int(Double(baseScore) * bonusMultiplier)
        }
    }
    
    // MARK: - Dynamic Difficulty System
    
    func calculateCurrentLevel() -> Int {
        // プログレッシブ難易度が無効の場合は常にレベル1
        guard gameSettings.numberedModeProgressive else { return 1 }
        
        let elapsedTime = actualPlaySeconds
        let levelInterval = gameSettings.numberedModeLevelInterval
        let maxLevel = gameSettings.numberedModeMaxLevel
        
        let calculatedLevel = Int(elapsedTime / levelInterval) + 1
        return min(maxLevel, calculatedLevel)
    }
    
    private func getNumberRangeForLevel(_ level: Int) -> (min: Int, max: Int, count: Int) {
        let startRange = gameSettings.numberedModeStartRange
        let maxRange = gameSettings.numberedModeMaxRange
        let maxLevel = gameSettings.numberedModeMaxLevel
        
        // レベルに応じた動的範囲計算
        let rangePerLevel = max(1, (maxRange - startRange) / maxLevel)
        let currentMax = min(maxRange, startRange + (level - 1) * rangePerLevel)
        let count = min(10, startRange + level - 1) // 最大10個まで
        
        return (min: 1, max: currentMax, count: count)
    }
    
    func generateRandomNumberSet(for level: Int) -> [Int] {
        let range = getNumberRangeForLevel(level)
        var selectedNumbers: [Int] = []
        
        // 特殊ルールに基づいて数字を生成
        switch gameSettings.numberedModeSpecialRule {
        case "reverse":
            // 逆順：大きい数字から小さい数字へ
            var availableNumbers = Array(Array(range.min...range.max).reversed())
            for _ in 0..<range.count {
                if let randomIndex = availableNumbers.indices.randomElement() {
                    let number = availableNumbers.remove(at: randomIndex)
                    selectedNumbers.append(number)
                }
            }
            return selectedNumbers.sorted(by: >)
            
        case "double":
            // 2倍数モード：2,4,6,8...
            let evenNumbers = Array(stride(from: 2, through: range.max, by: 2))
            let shuffled = evenNumbers.shuffled()
            selectedNumbers = Array(shuffled.prefix(min(range.count, shuffled.count)))
            return selectedNumbers.sorted()
            
        case "random":
            // ランダム順序：表示順序をランダムに
            var availableNumbers = Array(range.min...range.max)
            for _ in 0..<range.count {
                if let randomIndex = availableNumbers.indices.randomElement() {
                    let number = availableNumbers.remove(at: randomIndex)
                    selectedNumbers.append(number)
                }
            }
            return selectedNumbers // ソートしない（ランダム順序を保持）
            
        default:
            // 通常モード：ランダム選択後ソート
            var availableNumbers = Array(range.min...range.max)
            for _ in 0..<range.count {
                if let randomIndex = availableNumbers.indices.randomElement() {
                    let number = availableNumbers.remove(at: randomIndex)
                    selectedNumbers.append(number)
                }
            }
            return selectedNumbers.sorted()
        }
    }
    
    private func updateDynamicDifficulty() {
        let newLevel = calculateCurrentLevel()
        
        if newLevel != currentLevel {
            // レベルアップ処理
            currentLevel = newLevel
            levelStartTime = actualPlaySeconds
            currentNumberSet = generateRandomNumberSet(for: currentLevel)
            currentNumberIndex = 0
            nextExpectedNumber = currentNumberSet[0]
            numberedBubblesCount = getNumberRangeForLevel(currentLevel).count
            
            // レベルアップエフェクト
            if gameSettings.soundEnabled {
                audioService.playSFX(name: "level_up")
            }
            if gameSettings.vibrationEnabled {
                effectService.triggerSuccessFeedback()
            }
            
            // 新しいレベルでバブル再生成
            regenerateBubblesForNewLevel()
        }
    }
    
    private func regenerateBubblesForNewLevel() {
        // 既存のバブルをクリア（破裂中以外）
        bubbles.removeAll { !$0.isPopping }
        
        // 新しいレベルに適したバブルを生成
        generateBubbles()
    }
    
    func advanceToNextNumber() {
        currentNumberIndex += 1
        
        if currentNumberIndex >= currentNumberSet.count {
            // 現在のセットが完了、新しいセットを生成
            currentNumberSet = generateRandomNumberSet(for: currentLevel)
            currentNumberIndex = 0
            
            // パーフェクトチェインボーナス（設定で有効な場合のみ）
            if gameSettings.perfectChainEnabled {
                perfectChain += 1
            }
            
            // 新しい数字セットのバブルを画面に表示
            regenerateBubblesForNewLevel()
        }
        
        nextExpectedNumber = currentNumberSet[currentNumberIndex]
        
        // スピードボーナス計算（設定で有効な場合のみ）
        if gameSettings.speedBonusEnabled, let lastTime = lastCorrectTime {
            let responseTime = Date().timeIntervalSince(lastTime)
            let maxMultiplier = gameSettings.speedBonusMultiplier
            
            if responseTime < 1.0 { // 1秒以内の場合
                speedBonus = min(maxMultiplier, speedBonus + 0.1)
            } else {
                speedBonus = max(1.0, speedBonus - 0.05)
            }
        }
        
        lastCorrectTime = Date()
    }
    
    private func startGameLoop() {
        stopGameLoop() // 二重に始まっても 1 本だけにする
        displayLink = CADisplayLink(target: self, selector: #selector(updateGame))
        // 泡の動き（BubbleService の /60.0 と 1 フレームごとの減衰）は 1 秒 60 回の呼び出しを前提にしている。
        // 何も指定しないと iPad Pro（ProMotion）では 120 回まで呼ばれ、泡が 2 倍速くなりうるので 60 回までに抑える（#93）。
        displayLink?.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
        displayLink?.add(to: .main, forMode: .common)
    }
    
    private func stopGameLoop() {
        displayLink?.invalidate()
        displayLink = nil
    }
    
    @objc private func updateGame() {
        guard gameState == .playing else { return }
        
        // シャボン玉の位置とアニメーション更新
        bubbleService.updateBubbles(&bubbles)
        
        // 画面境界を越えたシャボン玉を削除
        removeBubblesOutOfBounds()
        
        // パフォーマンス監視とバブル数の動的調整（約1秒ごと）。
        // ungated で呼ぶことで、負荷上昇時の削減だけでなく回復時の補充も行われる（Issue #8）。
        if displayLink?.timestamp.truncatingRemainder(dividingBy: 1.0) ?? 0 < 0.02 {
            optimizePerformance()
        }
    }
    
    private func startGameTimer() {
        stopGameTimer() // 二重に始まっても 1 本だけにする
        gameTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.updateGameTimer()
            }
        }
    }
    
    private func stopGameTimer() {
        gameTimer?.invalidate()
        gameTimer = nil
    }
    
    func updateGameTimer() {
        guard gameState == .playing else { return }
        // のんびりは時間で終わらない（#93）
        if isRelaxMode { return }
        
        timeRemaining -= 0.1
        
        if timeRemaining <= 0 {
            timeRemaining = 0
            endGame()
        }
    }
    
    private func saveScore() {
        let gameScore = GameScore(
            score: score,
            bubblesPopped: bubblesPopped,
            accuracy: calculateAccuracy(),
            gameMode: effectiveGameMode,
            playDate: Date(),
            gameDuration: actualPlaySeconds,
            gameTimeLimit: effectiveGameTime
        )
        
        do {
            try scoreRepository.saveScore(gameScore)
            // 統計情報を自動更新
            try statisticsRepository.updateStatistics(with: gameScore)
        } catch {
            debugLog("Failed to save score or update statistics: \(error)")
        }
    }
    
    func calculateAccuracy() -> Double {
        return totalTaps > 0 ? Double(successfulTaps) / Double(totalTaps) : 0.0
    }
    
    private func removeBubblesOutOfBounds() {
        bubbles.removeAll { bubble in
            let margin: CGFloat = 100
            return bubble.position.x < -margin ||
                   bubble.position.x > screenBounds.width + margin ||
                   bubble.position.y < -margin ||
                   bubble.position.y > screenBounds.height + margin
        }
    }
    
    // MARK: - Touch Response Monitoring
    
    private func recordTouchResponseTime(startTime: CFTimeInterval) {
        let responseTime = CACurrentMediaTime() - startTime
        
        // 応答時間を記録
        touchResponseTimes.append(responseTime)
        
        // 履歴サイズを制限
        if touchResponseTimes.count > maxResponseTimeHistory {
            touchResponseTimes.removeFirst()
        }
        
        // 100ms以上の場合は警告ログ
        if responseTime > 0.1 {
            debugLog("⚠️ Touch response time exceeded 100ms: \(responseTime * 1000)ms")
        }
    }
    
    /// 平均タッチ応答時間を取得
    func getAverageTouchResponseTime() -> Double {
        guard !touchResponseTimes.isEmpty else { return 0.0 }
        let sum = touchResponseTimes.reduce(0.0, +)
        return sum / Double(touchResponseTimes.count)
    }
    
    /// タッチ応答性が良好かどうかを判定
    func isTouchResponseGood() -> Bool {
        return getAverageTouchResponseTime() <= 0.1 // 100ms以内
    }
    
    /// ゲーム設定を保存する
    func saveGameSettings() throws {
        try settingsRepository.saveSettings(gameSettings)
    }
    
    /// ゲーム設定を再読み込みする
    func reloadGameSettings() throws {
        if let loadedSettings = try settingsRepository.fetchSettings() {
            // 既存オブジェクトのプロパティを同期（SwiftDataの追跡を維持）
            gameSettings.bubbleCount = loadedSettings.bubbleCount
            gameSettings.gameTime = loadedSettings.gameTime
            gameSettings.bubbleMinRadius = loadedSettings.bubbleMinRadius
            gameSettings.bubbleMaxRadius = loadedSettings.bubbleMaxRadius
            gameSettings.animationSpeed = loadedSettings.animationSpeed
            gameSettings.soundEnabled = loadedSettings.soundEnabled
            gameSettings.vibrationEnabled = loadedSettings.vibrationEnabled
            gameSettings.gameMode = loadedSettings.gameMode
            gameSettings.isFirstLaunch = loadedSettings.isFirstLaunch
            gameSettings.bgmEnabled = loadedSettings.bgmEnabled
            gameSettings.bgmTrack = loadedSettings.bgmTrack
            gameSettings.bgmVolume = loadedSettings.bgmVolume
            gameSettings.sfxVolume = loadedSettings.sfxVolume
            gameSettings.numberedModeMaxLevel = loadedSettings.numberedModeMaxLevel
            gameSettings.numberedModeProgressive = loadedSettings.numberedModeProgressive
            gameSettings.numberedModeLevelInterval = loadedSettings.numberedModeLevelInterval
            gameSettings.numberedModeMaxRange = loadedSettings.numberedModeMaxRange
            gameSettings.numberedModeStartRange = loadedSettings.numberedModeStartRange
            gameSettings.speedBonusEnabled = loadedSettings.speedBonusEnabled
            gameSettings.speedBonusMultiplier = loadedSettings.speedBonusMultiplier
            gameSettings.perfectChainEnabled = loadedSettings.perfectChainEnabled
            gameSettings.perfectChainMultiplier = loadedSettings.perfectChainMultiplier
            gameSettings.numberedModeSpecialRule = loadedSettings.numberedModeSpecialRule
        }
    }
    
    deinit {
        displayLink?.invalidate()
        gameTimer?.invalidate()
    }
}
# のんびりモードと、のんびりが主役のメニュー（#93）実装計画

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** メニューで 1 回押すと、時間で終わらず、点も時間も出ない「のんびり」が始まるようにする。今の遊び方は「チャレンジ」としてそのまま残す。

**Architecture:** 「今回がのんびりか」は `GameViewModel` が持ち、保存する設定（`GameSettings`）には書かない。のんびりかどうかの判定は `GameViewModel.isRelaxMode` の 1 か所に集め、タイマー・終了・泡の速さ・HUD・終わりの画面がそれを読む。泡が止まらないための速さの下限は、純粋な関数 `BubbleDrift.velocity` に切り出して `BubbleService` から使う。

**Tech Stack:** Swift 5 / SwiftUI / SwiftData、`@Observable` の MVVM、Swift Testing、XCUITest（見た目の確認だけ・使い捨て）。

**Spec:** `docs/superpowers/specs/2026-12-13-relax-mode-design.md`

**実装中に足したもの（2026-12-13〜14。この計画の Task 1〜6 には書いていない）:** Task 6 の確認で、大きい文字のメニューの切れ（`cab7ac9`・`2657593`）と、描画が遊ぶほど遅くなる不具合が見つかった。後者は Task 7（`7ad8adf`: `BubbleView` の積み上がるアニメーションを消す）、Task 8（`f0eeada`: ゲームの更新を 1 秒 60 回までに抑える）、Task 9（`a68cb23`: 泡の速さの下限をチャレンジにも付ける。PO の決定）として入れた。あわせて、ゲームを二重に始めても更新とタイマーが 1 本だけになるようにした（コミット A `a6675dd`）。下の「チャレンジの泡の動きは変えない」に当たる記述は、Task 9 で変わっている。経緯と数字は設計書の「実装中に分かったこと」。

## Global Constraints

- 配信先の下限は `IPHONEOS_DEPLOYMENT_TARGET = 17.0` のまま。使う SF Symbols は `bubbles.and.sparkles.fill`（iOS 16.0 から）と `timer`（iOS 13.0 から）
- のんびりを遊んでも `GameSettings.gameMode` を書き換えない（`mainContext` の autosave で保存されてしまうため）
- のんびりでは、ハイスコアも統計も 1 件も保存しない。終了の効果音（`game_over`）と振動（`triggerErrorFeedback`）を出さない
- のんびりでは `timeRemaining` を減らさない（始めの値のまま）
- 泡の速さの下限は 1 秒あたり **12pt**。~~チャレンジは下限 0（今の動きのまま）~~ → Task 9 で全部の遊び方に 12pt
- 画面の自動ロックには触らない（`isIdleTimerDisabled` を足さない）
- チャレンジのボタンの識別子は `mainMenuGameStart` のまま。設定は `mainMenuSettings`、ハイスコアは `mainMenuHighScore` のまま
- 文言は ja / en / Base の 3 ファイルに同じキーで足す。`%d` には必ず `Int` を渡す
- テストは `SpyAudioService` を渡す（`AVAudioEngine` を起動する経路を作らない）
- `xcodebuild` は 1 本ずつ流す。使い捨ての確認は `perl -e 'alarm shift; exec @ARGV' 900 xcodebuild …` で時間の上限を付ける
- git に入るファイルに、端末やシミュレータの ID を書かない（`name=` で指定し、rc=70 のときだけその場で ID を引く）
- チュートリアル・設定画面・ストアのスクショ用の起動引数（`--screenshot=`）は変えない
- PR 本文は `Refs #93`（家で子どもに渡す確認と TestFlight は、マージ後でないと確かめられない）

### テストの流し方（各タスク共通）

```bash
cd /Users/shinya/workspace/claude/BubblePopGame
xcodebuild test -project app/BubblePopGame.xcodeproj -scheme BubblePopGame \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -only-testing:BubblePopGameTests/<スイートの型名> 2>&1 | tee /tmp/relax-test.log \
  | grep -iE "Suite.*(started|passed|failed)|Test case .* (passed|failed)|error:"
```

- スイート単位で流し、`Test case '…' passed|failed` の行が実際に出たことを読む（0 件の SUCCEEDED を信じない）
- rc=70（Unable to find a device）はテストの失敗ではない。`xcrun simctl list devices available` で ID を引き、`id=` で流し直す
- 件数を書くときは xcresult の集計で数える（プロジェクトの CLAUDE.md「SwiftTesting のテスト結果確認」）

## Review Focus

仕様が含んでいるが見落としやすい 6 つ。それぞれのテスト・確認は、持ち主のタスクに入れてある。

0. **Release（TestFlight・配信版）で「のんびり」を押す** → DEBUG と同じく時間で終わらない。今の `effectiveGameMode` は `#if DEBUG … #else … #endif` の形なので、のんびりの判定を DEBUG 側の枝に書くと、ユニットテストも Debug の確認も全部通ったまま、配信版だけ 30 秒のチャレンジになる（Task 2 の Interfaces の決まり、Task 6 Step 6 の Release のプローブ）
1. **設定が「数字順」の人が「のんびり」を押す** → 数字の泡が 1 つも出ず、時間のペナルティも付かない（Task 2 `relaxIgnoresNumberedSetting`）
2. **のんびりの後にチャレンジを遊ぶ（2 周目）** → 時間切れで終わり、ハイスコアが 1 件増え、~~泡の速さの下限が 0 に戻っている（`minimumSpeedFollowsSession`）~~ → 下限は 12 のまま（`minimumSpeedIsSetInEveryMode`）（Task 2 `challengeAfterRelaxEndsAndSaves`）
3. **のんびり中にポーズして再開する／ポーズから終了する** → 再開後ものんびりのまま時間で終わらない。終了しても保存も「エラー」の振動も出ない（Task 2 `pauseResumeKeepsRelax`、`relaxEndSavesNothing`）
4. **画面サイズが届く前に「のんびり」を押す（#23 の保留）** → サイズが届いたとき、チャレンジではなくのんびりで始まる（Task 2 `pendingStartKeepsRelax`）
5. **速さが 0・負の下限・数でない値（NaN）の泡** → 0 の泡は下限の速さで動き出し、NaN を他へ広げず、下限 0 以下では何も変えない（Task 1 `zeroVelocityGetsFallbackDirection`、`nonFiniteVelocityIsReplaced`、`nonPositiveFloorChangesNothing`）

---

### Task 1: 泡の速さの下限（`BubbleDrift` と `BubbleService.setMinimumSpeed`）

**Files:**
- Create: `app/BubblePopGame/Services/BubbleDrift.swift`
- Modify: `app/BubblePopGame/Services/BubbleService.swift`（protocol :11-22、`BubbleServiceImpl` の保持値 :28-33、`updateBubbles` の減衰の直後 :140-142）
- Modify: `app/BubblePopGameTests/SettingsReflectionTests.swift`（`SpyBubbleService` :17-）
- Test: `app/BubblePopGameTests/BubbleDriftTests.swift`（新規）

**Interfaces:**
- Produces:
  - `enum BubbleDrift { static func velocity(_ velocity: CGVector, minimumSpeed: Double, fallbackAngle: Double) -> CGVector }`
  - `protocol BubbleService` に `func setMinimumSpeed(_ pointsPerSecond: Double)`
  - `SpyBubbleService.lastMinimumSpeed: Double?`（`private(set)`。呼ばれるたびに上書き）

- [ ] **Step 1: 落ちるテストを書く**（`BubbleDriftTests.swift`、`@Suite("泡の速さの下限 (#93)")`）

```swift
// 純粋な関数
@Test func slowBubbleIsRaisedToFloorKeepingDirection() {
    let v = BubbleDrift.velocity(CGVector(dx: 3, dy: 4), minimumSpeed: 12, fallbackAngle: 0)   // 速さ 5
    #expect(abs(hypot(v.dx, v.dy) - 12) < 0.0001)
    #expect(abs(v.dx / v.dy - 0.75) < 0.0001)          // 向きは 3:4 のまま
}
@Test func fastBubbleIsUnchanged() {
    #expect(BubbleDrift.velocity(CGVector(dx: 30, dy: -40), minimumSpeed: 12, fallbackAngle: 0) == CGVector(dx: 30, dy: -40))
}
@Test func zeroVelocityGetsFallbackDirection() {
    let v = BubbleDrift.velocity(.zero, minimumSpeed: 12, fallbackAngle: .pi / 2)
    #expect(abs(v.dx) < 0.0001); #expect(abs(v.dy - 12) < 0.0001)
}
@Test func nonFiniteVelocityIsReplaced() {
    let v = BubbleDrift.velocity(CGVector(dx: .nan, dy: 1), minimumSpeed: 12, fallbackAngle: 0)
    #expect(v.dx.isFinite && v.dy.isFinite); #expect(abs(hypot(v.dx, v.dy) - 12) < 0.0001)
}
@Test func nonPositiveFloorChangesNothing() {
    #expect(BubbleDrift.velocity(CGVector(dx: 1, dy: 0), minimumSpeed: 0, fallbackAngle: 0) == CGVector(dx: 1, dy: 0))
    #expect(BubbleDrift.velocity(CGVector(dx: 1, dy: 0), minimumSpeed: -5, fallbackAngle: 0) == CGVector(dx: 1, dy: 0))
}

// BubbleServiceImpl（screenBounds は 400x800）
@Test func floorHoldsFor30SecondsOfFrames() {
    let service = BubbleServiceImpl(screenBounds: CGRect(x: 0, y: 0, width: 400, height: 800))
    service.setMinimumSpeed(12)
    var bubbles = service.generateRandomBubbles(count: 20, screenBounds: CGRect(x: 0, y: 0, width: 400, height: 800))
    bubbles[0].velocity = .zero
    for _ in 0..<1_800 { service.updateBubbles(&bubbles) }          // 60fps の 30 秒ぶん
    #expect(bubbles.allSatisfy { hypot($0.velocity.dx, $0.velocity.dy) >= 11.999 })
}
@Test func withoutFloorBehaviourIsUnchanged() {                       // チャレンジは今のまま
    let service = BubbleServiceImpl(screenBounds: CGRect(x: 0, y: 0, width: 400, height: 800))
    var bubbles = [Bubble(position: CGPoint(x: 200, y: 400), velocity: CGVector(dx: 10, dy: 0), radius: 30,
                          type: .normal, number: nil, color: .blue, alpha: 1.0, animationPhase: 0)]
    service.updateBubbles(&bubbles)
    #expect(abs(bubbles[0].velocity.dx - 9.98) < 0.0001)              // 10 * 0.998
}
@Test func floorCanBeTurnedOffAgain() {                               // 2 周目: 12 → 0 に戻す
    let service = BubbleServiceImpl(screenBounds: CGRect(x: 0, y: 0, width: 400, height: 800))
    service.setMinimumSpeed(12); service.setMinimumSpeed(0)
    var bubbles = [Bubble(position: CGPoint(x: 200, y: 400), velocity: CGVector(dx: 1, dy: 0), radius: 30,
                          type: .normal, number: nil, color: .blue, alpha: 1.0, animationPhase: 0)]
    service.updateBubbles(&bubbles)
    #expect(abs(bubbles[0].velocity.dx - 0.998) < 0.0001)
}
```

- [ ] **Step 2: 流して、コンパイルエラー（`BubbleDrift` が無い）で落ちることを確かめる**（`-only-testing:BubblePopGameTests/BubbleDriftTests`）

- [ ] **Step 3: `BubbleDrift.velocity` を `Services/BubbleDrift.swift` に書く**

決まり: `minimumSpeed <= 0` なら入力をそのまま返す。速さ（`hypot`）が数でない、または 0 なら、`fallbackAngle` の向きに速さ `minimumSpeed`。0 より大きく下限より小さいなら、向きを保って下限まで伸ばす。下限以上ならそのまま。

- [ ] **Step 4: `BubbleService` に `setMinimumSpeed` を足す**

`BubbleServiceImpl` は `private var minimumSpeed: Double = 0` に保存する。`updateBubbles` の減衰 2 行（`velocity.dx *= 0.998`／`dy`）の直後で `bubbles[i].velocity = BubbleDrift.velocity(bubbles[i].velocity, minimumSpeed: minimumSpeed, fallbackAngle: Double.random(in: 0..<(2 * .pi)))` を呼ぶ。割れている途中の泡は、手前の `continue` で今までどおり通らない。`SpyBubbleService` は `wrapped` に渡し、`lastMinimumSpeed` に記録する。

- [ ] **Step 5: `BubbleDriftTests` と、今ある `BubbleServiceTests`・`SettingsReflectionTests` を流して通ることを確かめる**

- [ ] **Step 6: コミット**

```bash
git add app/BubblePopGame/Services/BubbleDrift.swift app/BubblePopGame/Services/BubbleService.swift \
  app/BubblePopGameTests/BubbleDriftTests.swift app/BubblePopGameTests/SettingsReflectionTests.swift
git commit -m "feat: 泡の速さに下限を置けるようにする（#93）"
```

---

### Task 2: のんびりの遊び方を `GameViewModel` に足す

**Files:**
- Modify: `app/BubblePopGame/Models/GameMode.swift`（`case relax = "relax"` を足す）
- Modify: `app/BubblePopGame/ViewModels/GameViewModel.swift`（`effectiveGameMode` :100-106、`endGame` :314-333、`generateBubbles` :516-541、`updateGameTimer` :757-766）
- Modify: `app/BubblePopGameTests/AudioSettingsTests.swift`（`SpyAudioService` :13-39）、`app/BubblePopGameTests/PerformanceAndDITests.swift`（`SpyEffectService` :19-33）
- Test: `app/BubblePopGameTests/RelaxModeTests.swift`（新規）

**Interfaces:**
- Consumes: Task 1 の `BubbleService.setMinimumSpeed(_:)`、`SpyBubbleService.lastMinimumSpeed`
- Produces（`GameViewModel`）:
  - `private(set) var isRelaxSession: Bool`（初めは `false`）
  - `var isRelaxMode: Bool { effectiveGameMode == GameMode.relax.rawValue }` — のんびりの出し分けは全部これを読む
  - `func startRelaxGame()`（`isRelaxSession = true` にして `startGame()`）
  - `func startChallengeGame()`（`isRelaxSession = false` にして `startGame()`）
  - `startGame()` は遊び方を変えない（「もう一度」と、画面サイズ待ちの再開が、同じ遊び方で始まる）
  - `var challengeSeconds: Int { Int(effectiveGameTime) }`
  - `static let relaxMinimumBubbleSpeed: Double = 12.0`
  - `func updateGameTimer()`（`private` を外す。テストから時計を進めるため）
- Produces（テストの代役）: `SpyAudioService.playedSFX: [String]`、`SpyAudioService.fadeOutCount: Int`、`SpyEffectService.errorFeedbackCount: Int`

`effectiveGameMode` の優先順は「`isRelaxSession` なら `"relax"` ＞ DEBUG の `debugGameModeOverride` ＞ `gameSettings.gameMode`」。**`isRelaxSession` の判定は `#if DEBUG` の外（関数の先頭）に置く**。DEBUG の枝の中に書くと、Release では効かない。

- [ ] **Step 1: 代役に記録を足す**（`playSFX` で `playedSFX.append(name)`、`fadeOutBGM` で `fadeOutCount += 1`、`triggerErrorFeedback` で `errorFeedbackCount += 1`）

- [ ] **Step 2: 落ちるテストを書く**（`RelaxModeTests.swift`、`@MainActor @Suite("のんびりモード (#93)")`）

フィクスチャ `make(gameMode: String = "normal", gameTime: Double = 30, bounds: CGRect? = CGRect(x: 0, y: 0, width: 400, height: 800))` は、`vm`・`audio: SpyAudioService`・`effect: SpyEffectService`・`bubble: SpyBubbleService`・`scores: ScoreRepositoryImpl`・`stats: StatisticsRepositoryImpl` を返す。設定は `soundEnabled = true`・`vibrationEnabled = true`・`bgmEnabled = true`（鳴らない・震えないことを、設定が ON のまま確かめるため）。`deviceService` は `FakeDeviceService`、`performanceService` は `FakePerformanceService`（泡の数が負荷で揺れないように）。`bounds` が `nil` のときは `updateScreenBounds` を呼ばない。各テストの最後は `vm.pauseGame()` か `vm.endGame()` で、本物のタイマーを止める。

`tick(_ vm:, _ n: Int)` は `updateGameTimer()` を n 回呼ぶ。5 分ぶんは 3,000 回。

| テスト名 | やること | 期待 |
| --- | --- | --- |
| `relaxDoesNotEndByTime` | `startRelaxGame()` → `tick(3_000)` | `gameState == .playing`、`timeRemaining == 30`、`isRelaxMode` |
| `challengeEndsByTime` | `startChallengeGame()` → `tick(310)` | `gameState == .gameOver`、`scores.fetchHighScores(limit: 10).count == 1` |
| `missTapDoesNothing` | `startRelaxGame()` → 泡のない場所（`CGPoint(x: -500, y: -500)`）を 10 回押す → `tick(3_000)` | `.playing`、`bubblesPopped == 0`、`timeRemaining == 30`、`timePenalty == 0` |
| `relaxEndSavesNothing` | `startRelaxGame()` → 泡を 1 つ割る → `pauseGame()` → `endGame()` | `gameState == .gameOver`、ハイスコア 0 件、`stats.fetchStatistics()` が `nil` か `totalGamesPlayed == 0`、`!audio.playedSFX.contains("game_over")`、`effect.errorFeedbackCount == 0`、`audio.fadeOutCount == 1`、`bubblesPopped == 1` |
| `relaxIgnoresNumberedSetting` | `make(gameMode: "numbered")` → `startRelaxGame()` → 泡を 3 つ割る | `gameSettings.gameMode == "numbered"`、`effectiveGameMode == "relax"`、`bubbles.allSatisfy { $0.type == .normal }`、`timePenalty == 0`、`timeRemaining == 30` |
| `playAgainStaysRelax` | `startRelaxGame()` → `endGame()` → `startGame()` → `tick(3_000)` | `isRelaxMode`、`.playing`、`bubblesPopped == 0` |
| `challengeAfterRelaxEndsAndSaves` | `startRelaxGame()` → `endGame()` → `gameState = .menu` → `startChallengeGame()` → `tick(310)` | `.gameOver`、ハイスコア 1 件、`audio.playedSFX.contains("game_over")`、`effect.errorFeedbackCount == 1` |
| `relaxAfterChallengeDoesNotEnd` | `startChallengeGame()` → `tick(310)` → `gameState = .menu` → `startRelaxGame()` → `tick(3_000)` | `.playing`、`timeRemaining == 30`、ハイスコアは 1 件のまま |
| `minimumSpeedFollowsSession` | `startRelaxGame()` → 読む → `endGame()` → `startChallengeGame()` → 読む | `bubble.lastMinimumSpeed` が 12 → 0 |
| `pauseResumeKeepsRelax` | `startRelaxGame()` → `pauseGame()` → `resumeGame()` → `tick(3_000)` | `.playing`、`isRelaxMode` |
| `pendingStartKeepsRelax` | `make(bounds: nil)` → `startRelaxGame()` → 読む → `updateScreenBounds(400x800)` → `tick(3_000)` | 先は `gameState != .playing`、後は `.playing`、`isRelaxMode`、`bubbles.count == 20` |
| `popRefillsKeepBubbleCount`（async） | `startRelaxGame()` → `let n = bubbles.count` → `tick(3_000)` → 先頭の泡の位置を押す → 600ms 待つ | `bubbles.count == n`、`bubblesPopped == 1` |
| `debugOverrideRelaxWins` | `debugGameModeOverride = "relax"` → `startChallengeGame()` → `tick(3_000)` | `isRelaxMode`、`.playing` |
| `relaxButtonBeatsDebugOverride` | `debugGameModeOverride = "numbered"` → `startRelaxGame()` | `effectiveGameMode == "relax"` |
| `challengeSecondsFollowsSettings` | `make(gameTime: 60)` → 読む → `debugGameTimeOverride = 45` → 読む | 60 → 45 |
| `relaxIsAValidDebugGameMode` | `GameMode(rawValue: "relax")` | `.relax`（`ContentView` はこの判定で `--game-mode=relax` を受け付ける。`ContentView` は変えない） |

「泡を割る」は `vm.handleBubbleTap(at: vm.bubbles[0].position)`。

- [ ] **Step 3: 流して、コンパイルエラー（`startRelaxGame` が無い）で落ちることを確かめる**（`-only-testing:BubblePopGameTests/RelaxModeTests`）

- [ ] **Step 4: `GameMode.relax` と、上の Interfaces の 7 つを `GameViewModel` に足す**

- [ ] **Step 5: のんびりの 3 つの分かれ道を書く**
  - `updateGameTimer()`: `gameState == .playing` の確認の後、`isRelaxMode` なら何もせず戻る
  - `endGame()`: `isRelaxMode` のときは、`gameState = .gameOver`・ループとタイマーを止める・`fadeOutBGM(duration: 1.0)`・`performanceService.stopMonitoring()` だけ。`game_over` の効果音・`triggerErrorFeedback()`・`saveScore()` は呼ばない
  - `generateBubbles()`: `updateBubbleConfig` の直後に `bubbleService.setMinimumSpeed(isRelaxMode ? Self.relaxMinimumBubbleSpeed : 0)`

  ほかの分岐（`effectiveGameMode == "numbered"` の 7 か所）は触らない。`"relax"` は「数字順でない」側に入り、通常と同じに動く。

- [ ] **Step 6: `RelaxModeTests` を流して 16 件とも通ることを確かめる**

- [ ] **Step 7: ユニットテストを全部流し、今までのテストが 1 件も落ちていないことを確かめる**（`-only-testing:BubblePopGameTests`。件数は xcresult で数える）

- [ ] **Step 8: コミット**

```bash
git add app/BubblePopGame/Models/GameMode.swift app/BubblePopGame/ViewModels/GameViewModel.swift \
  app/BubblePopGameTests/RelaxModeTests.swift app/BubblePopGameTests/AudioSettingsTests.swift \
  app/BubblePopGameTests/PerformanceAndDITests.swift
git commit -m "feat: 時間で終わらず記録も残さない「のんびり」の遊び方を足す（#93）"
```

---

### Task 3: メニューをボタン 2 つにする

**Files:**
- Modify: `app/BubblePopGame/Views/Menu/MenuView.swift`（:27-87 のボタン 3 つ）
- Modify: `app/BubblePopGame/ja.lproj/Localizable.strings`、`en.lproj/Localizable.strings`、`Base.lproj/Localizable.strings`
- Modify: `app/BubblePopGameTests/LocalizationKeysTests.swift`（必須キーの配列を 1 つ足す）

**Interfaces:**
- Consumes: Task 2 の `startRelaxGame()`、`startChallengeGame()`、`challengeSeconds`
- Produces: 識別子 `mainMenuRelaxStart`（新規）。`mainMenuGameStart`・`mainMenuSettings`・`mainMenuHighScore` はそのまま

文言（Base は en と同じ値）:

| キー | ja | en |
| --- | --- | --- |
| `menu_relax_start`（新規） | `のんびり あそぶ` | `Relax & Pop` |
| `menu_challenge_start_format`（新規） | `%dびょう チャレンジ` | `%d-sec Challenge` |
| `accessibility_relax_start_hint`（新規） | `タップすると、時間制限なしでシャボン玉を割れます` | `Tap to pop bubbles with no time limit` |
| `menu_start_game`（削除） | — | — |
| `accessibility_start_game`（削除） | — | — |

`accessibility_start_game_hint` は、チャレンジのボタンのヒントとして残す。

- [ ] **Step 1: `LocalizationKeysTests` に `relaxModeKeys = ["menu_relax_start", "menu_challenge_start_format", "accessibility_relax_start_hint"]` を足し、必須キーの確認に含める。流して、3 キーが無くて落ちることを確かめる**

- [ ] **Step 2: 3 つの文言ファイルを上の表どおりに直す**（削除する 2 キーは、`grep -rn "menu_start_game\|accessibility_start_game\"" app --include='*.swift'` が `MenuView.swift` だけを返すことを確かめてから消す）

- [ ] **Step 3: `MenuView` を作り直す**
  - 上から: タイトル（今のまま）→「のんびり あそぶ」→ チャレンジ → 余白 → 設定・ハイスコアの横並び
  - 「のんびり あそぶ」: `bubbles.and.sparkles.fill` の絵 + `menu_relax_start`。塗り（`Color.blue.accessible()`）・白文字・`.title` の太字・縦の余白はチャレンジの 2 倍ほど。押すと `startRelaxGame()` の後に `playSFX("button_tap")`。識別子 `mainMenuRelaxStart`、読み上げは `menu_relax_start` と `accessibility_relax_start_hint`
  - チャレンジ: `timer` の絵 + `String(format: NSLocalizedString("menu_challenge_start_format", …), gameViewModel.challengeSeconds)`。枠だけ（塗りなし・枠線 `Color.blue.accessible()`）・`.title3`。押すと `startChallengeGame()` の後に `playSFX("button_tap")`。識別子 `mainMenuGameStart`、読み上げのラベルは見えている文言と同じ、ヒントは `accessibility_start_game_hint`
  - 設定・ハイスコア: `HStack` で横並び、`.subheadline`、今の色・今の文言キー・今の識別子・今の読み上げ
  - 4 つとも `.accessibilityElement(children: .ignore)` と `.accessibilityAddTraits(.isButton)` を今までどおり付ける
  - 文字が大きい設定でも切れないよう、ボタンの文言に `.minimumScaleFactor(0.7)` と `.lineLimit(2)` を付ける

- [ ] **Step 4: `LocalizationKeysTests` を流して通ることを確かめ、Debug でビルドが通ることを確かめる**

- [ ] **Step 5: コミット**

```bash
git add app/BubblePopGame/Views/Menu/MenuView.swift app/BubblePopGame/ja.lproj/Localizable.strings \
  app/BubblePopGame/en.lproj/Localizable.strings app/BubblePopGame/Base.lproj/Localizable.strings \
  app/BubblePopGameTests/LocalizationKeysTests.swift
git commit -m "feat: メニューを「のんびり」と「チャレンジ」のボタン 2 つにする（#93）"
```

---

### Task 4: のんびり中の画面（HUD）

**Files:**
- Modify: `app/BubblePopGame/Views/Game/GameView.swift`（HUD :30-141）

**Interfaces:**
- Consumes: Task 2 の `isRelaxMode`
- Produces: 識別子 `relaxPoppedCount`（割った数）、`gamePauseButton`（ポーズ。チャレンジの HUD にも同じ識別子を付ける）

- [ ] **Step 1: ポーズボタン（今の :109-124）を `GameView` の中の `private var pauseButton: some View` に切り出し、識別子 `gamePauseButton` を付ける**（見た目と読み上げは変えない）

- [ ] **Step 2: HUD を `viewModel.isRelaxMode` で分ける**
  - のんびり: 左に `bubbles.and.sparkles.fill` の絵 + `Text("\(viewModel.bubblesPopped)")`（`.title2` の太字・白・`.monospacedDigit()`）を、今の HUD と同じ黒 40% の角丸の上に小さく置く。右にポーズボタン。読み上げは `accessibility_bubbles_popped`、識別子 `relaxPoppedCount`。スコア・連鎖・レベル・残り時間・`ProgressView` は出さない
  - チャレンジ: 今の HUD と `ProgressView` を 1 文字も変えずに出す（ポーズボタンの切り出しを除く）
  - ポーズのオーバーレイ（`PauseOverlayView`）は両方で今までどおり出す

- [ ] **Step 3: Debug でビルドが通り、`RelaxModeTests` と `TutorialAndChainDisplayTests` が通ることを確かめる**（見た目は Task 6 で撮る）

- [ ] **Step 4: `git diff app/BubblePopGame/Views/Game/GameView.swift | cat -e` で、触っていない空行の行末スペースが消えていないことを確かめてからコミット**

```bash
git add app/BubblePopGame/Views/Game/GameView.swift
git commit -m "feat: のんびり中は割った数とポーズだけを出す（#93）"
```

---

### Task 5: のんびりの終わりの画面

**Files:**
- Modify: `app/BubblePopGame/Views/GameOver/GameOverView.swift`
- Modify: 文言 3 ファイル、`app/BubblePopGameTests/LocalizationKeysTests.swift`

**Interfaces:**
- Consumes: Task 2 の `isRelaxMode`、`startGame()`（同じ遊び方でもう一度）
- Produces: 識別子 `relaxResultCount`、`gameOverPlayAgain`、`gameOverBackToMenu`（後ろの 2 つはチャレンジの画面にも付ける）

文言: `gameover_relax_popped_format`（新規）= ja `%dこ われたね！` / en・Base `You popped %d!`

- [ ] **Step 1: `relaxModeKeys` に `gameover_relax_popped_format` を足し、流して落ちることを確かめる**

- [ ] **Step 2: 文言を 3 ファイルに足す**

- [ ] **Step 3: `GameOverView` を `viewModel.isRelaxMode` で分ける**
  - のんびり: `gameover_title`（今の見た目）と、`String(format: …"gameover_relax_popped_format"…, viewModel.bubblesPopped)`（`.title` の太字、識別子 `relaxResultCount`）だけ。`gameover_congratulations`・`ScoreCard` 4 枚・「詳細統計」のボタンと中身は出さない
  - ボタンは「もう一度プレイ」（`viewModel.startGame()`）と「メニューに戻る」（`viewModel.gameState = .menu`）。今のボタンの見た目・効果音・0.7 秒の押せない時間をそのまま使う（2 つのボタンは切り出して両方の画面で使い回す）
  - チャレンジ: 今の画面のまま（識別子 2 つを足すだけ）

- [ ] **Step 4: `LocalizationKeysTests`・`GameOverResultTests` を流して通ることを確かめる**

- [ ] **Step 5: `git diff … | cat -e` で空行を確かめてからコミット**

```bash
git add app/BubblePopGame/Views/GameOver/GameOverView.swift app/BubblePopGame/ja.lproj/Localizable.strings \
  app/BubblePopGame/en.lproj/Localizable.strings app/BubblePopGame/Base.lproj/Localizable.strings \
  app/BubblePopGameTests/LocalizationKeysTests.swift
git commit -m "feat: のんびりの終わりは「おしまい！」と割った数だけにする（#93）"
```

---

### Task 6: 見た目の確認（使い捨て）と、PR の準備

リポには入れない。scratchpad に `git worktree add --detach <scratchpad>/relax-probe HEAD` を作り、そこの `BubblePopGameUITests/` に使い捨ての XCUITest を 1 ファイル置いて `-testPlan Full -only-testing:BubblePopGameUITests/<型名>` で流す。

**始める前**: `xcrun simctl list devices booted` と `pgrep -fl xcodebuild` で、別のリポのセッションが Simulator を使っていないことを確かめる。1 本ずつ流す。終わったら `xcrun simctl terminate <SIM> com.asapapalab.BubblePopGame`（BGM が鳴り続けるため）と worktree の削除。

- [ ] **Step 1: 使い捨ての XCUITest を書く**（1 本の流れ。各所で `app.screenshot()` を保存し、`staticTexts`・`buttons` のラベルを書き出す）

  1. 起動（`--skip-tutorial --game-time=30`）→ メニュー: `mainMenuRelaxStart`・`mainMenuGameStart`・`mainMenuSettings`・`mainMenuHighScore` が 4 つとも存在し、押せる（`isHittable`）
  2. `mainMenuRelaxStart` を押す → `relaxPoppedCount` が出るまで待つ（**着いたことを確かめてから次へ**。起動直後の 1 回目のタップは届かないことがある）
  3. のんびりの画面: `app.progressIndicators.count == 0`。ja では「スコア」「残り時間」、en では "Score"・"Time" を含む `staticTexts` が 0 件
  4. 35 秒待つ → まだ `relaxPoppedCount` がある（30 秒で終わらない。**時計を終わりまで進めて確かめる**）。泡が動いているかは、待つ前後の screenshot を見比べる
  5. 画面の中央あたりを数回押す → `relaxPoppedCount` のラベルの数が増えることがある（当たらなくても失敗にしない。数は記録する）
  6. `gamePauseButton` → 3 秒待つ → `pauseEndButton` → 確認の「終了」→ `relaxResultCount` が出る。`gameOverPlayAgain`・`gameOverBackToMenu` があり、「詳細統計」のボタンが無い
  7. `gameOverPlayAgain` → `relaxPoppedCount` が出る（**2 周目ものんびり**）→ ポーズ → 終了 → `gameOverBackToMenu` → メニュー
  8. `mainMenuHighScore` → 記録が増えていない（1 の直後にも同じ画面を撮っておき、のんびりを 2 回遊んだ後と見比べる）→ メニューへ戻る
  9. `mainMenuGameStart` → 35 秒待つ → チャレンジの終わりの画面（`ScoreCard` あり）が出る（**のんびりの後のチャレンジが時間で終わる**）
  10. （`--game-time=` を付けずに起動し直して）メニューのチャレンジのラベルの秒数を読む → `mainMenuSettings` → 制限時間の Stepper を 1 回増やす → 戻る → ラベルの秒数が増えている。`ContentView.swift:63-74` はメニューに戻るたびに設定を読み直しているので変わるはずだが、画面で確かめる。変わらなければ Task 3 に戻り、メニューが読み直した後の値で描き直すように直してユニットテストを足す。確かめたら Stepper を元の値に戻す

- [ ] **Step 2: 次の組み合わせで流し、screenshot を目で見る**

  | 端末（`name=`） | 言語 | 見る所 |
  | --- | --- | --- |
  | iPhone 17 Pro | ja | 全部の流れ |
  | iPhone 17 Pro | en（`-AppleLanguages (en) -AppleLocale en_US`） | メニュー・のんびり・終わりの文言が切れていない |
  | iPhone SE (3rd generation) | ja | メニューの 4 つが 1 画面に収まり、重なっていない |
  | iPhone SE (3rd generation) | ja・文字サイズ最大（`-UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL`。**効くかは未確認**。効かなければ `xcrun simctl ui <SIM> content_size` で設定し、終わったら元に戻す） | メニューの 4 つが押せる。文言が「…」で切れていない |
  | iPad Air 13-inch (M3) | ja | メニューとのんびりの画面の間延び・HUD の位置 |

- [ ] **Step 3: 初回起動の経路を 1 回流す**（アプリを入れていないシミュレータを選ぶ。`--skip-tutorial` なしで起動 → チュートリアルを「スキップ」→ メニューに 4 つのボタン → `mainMenuRelaxStart` → `relaxPoppedCount`。いつも使うシミュレータのアプリは消さない）

- [ ] **Step 4: 泡の速さを見て決める**: Step 1 の 4 の前後の screenshot と、Simulator の画面を数十秒見て、「ゆっくり漂っている」と見えるか。速すぎる・遅すぎるなら `relaxMinimumBubbleSpeed` を直し、理由を設計書の「泡が止まらないようにする」に 1 行書き、`RelaxModeTests.minimumSpeedFollowsSession` の値も合わせる

- [ ] **Step 5: 既存の UITest を 1 回流す**（`-testPlan Full`。メニューの識別子を使っている 2 ファイルが通ること。flaky で落ちたら、落ちたテスト名と、`origin/main` でも同じかを書く）

- [ ] **Step 6: Release 構成で「のんびり」が時間で終わらないことを確かめる**（配信版と同じ `#else` 側を通す）

  手順はプロジェクトの CLAUDE.md「Release でしか出ない差」のとおり。使い捨ての worktree で `BubblePopGameTests/*.swift` を外して空のテスト 1 件にし、`-configuration Release -testPlan Full -only-testing:BubblePopGameUITests/<型名>` で流す。Release は `--skip-tutorial` も `--game-time=` も読まないので、アプリを入れていないシミュレータで起動し、チュートリアルは「スキップ」で抜ける。流れ: メニュー → `mainMenuRelaxStart` → `relaxPoppedCount` が出る → **35 秒待っても `relaxPoppedCount` がある**（設定の初期値は 30 秒）→ ポーズ → 終了 → `relaxResultCount`。あわせて `-configuration Release -destination 'generic/platform=iOS Simulator'` のビルドが通ることも見る

- [ ] **Step 7: 設計書のステータスと「未確認」を、確かめた結果で直してコミットする。PR の本文を下書きする**（`feat: のんびりモードと、のんびりが主役のメニュー（#93）`、`Refs #93`、Step 2 の screenshot、マージ前の手動確認チェックリスト、マージ後に見ること = Xcode Cloud の Test・Archive・TestFlight の 3 つが成功／TestFlight の実機でのんびりを数分遊び、動きがカクつかないか／家で子どもに渡してボタンの前で止まらないか）。**push と PR の作成は、PO に closed 質問で許可をもらってから**

## この計画に入れていないもの

- チュートリアルの作り直し、設定画面の名前の変更、ストアのスクショ用の `--screenshot=game-relax`（設計書「作らないもの」。スクショは 1.1.4 の 4 つ目の作業）
- 連続ボーナス 0 点・#137・チャレンジの終わりの振動（1.1.4 の 2 つ目の作業）
- `docs/RELEASE_v1.1.4.md` と What's New（4 つそろってから）

# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## 開発ルール
- 全て日本語で回答すること
- tasks.mdファイルに則り、小さなタスクサイズでイテレーティブに開発を進めること
- 要件や設計は、requirements.mdとdesign.mdを参照すること
- 各タスク終了時にビルドやテストが問題なくパスすることを確認し、コミットすること

## プロジェクト概要
シャボン玉消しゲームのiOSアプリケーション。SwiftUI、SwiftData、MVVMアーキテクチャを使用。

## ビルドとテスト
```bash
# Xcodeプロジェクトを開く
open app/BubblePopGame.xcodeproj

# コマンドラインビルド（destinationは利用可能なシミュレータに合わせる）
xcodebuild -project app/BubblePopGame.xcodeproj -scheme BubblePopGame -configuration Debug -destination 'platform=iOS Simulator,name=iPhone 17 Pro' build

# テスト実行（UnitTestのみに絞ると UITest 起動失敗の影響を避けられる）
xcodebuild test -project app/BubblePopGame.xcodeproj -scheme BubblePopGame -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:BubblePopGameTests

# Release ビルド（シミュレータ向け、警告検出に有用）
# -sdk iphonesimulator と name 指定を組み合わせると「Unable to find a device」で rc=70 になった（2026-12-02）
xcodebuild build -project app/BubblePopGame.xcodeproj -scheme BubblePopGame -configuration Release -destination 'generic/platform=iOS Simulator'

# クリーンビルド
xcodebuild clean -project app/BubblePopGame.xcodeproj -scheme BubblePopGame
```

### テストプランの使い分け（#44）
本プロジェクトは共有スキーム + 2 つのテストプランを持つ:
- **`CI`（デフォルト, UnitTest のみ・並列）**: 毎回の CI / ローカル開発用。`-testPlan` を省略すると `CI` が使われる（bare `xcodebuild test` で UITest 0 件をローカル実証済み）。明示するなら `-testPlan CI`。⚠️ Xcode Cloud は既存ワークフローがテストターゲットを明示列挙している場合、ASC 側で「CI テストプランを使う」設定変更が 1 回必要（リポからは変更不可）。
- **`Full`（UnitTest + UITest）**: リリース前 / 手動のみ。`xcodebuild test ... -testPlan Full` で明示指定。

UITest は起動コストが高く flaky なため毎回 CI からは除外している（別枠）。テストプラン実体は `app/CI.xctestplan` / `app/Full.xctestplan`、スキームは `app/BubblePopGame.xcodeproj/xcshareddata/xcschemes/BubblePopGame.xcscheme`。

#### 最適化・調査の進め方（#44 で得た知見）
- ✅ **「遅い／重い」系の最適化 issue は、コード読みの推測で犯人を決め打たず、まず工程別の時間内訳を実測してから方針を固める**。#44 では advisor が「`CI/CD が遅い ≠ テスト実行が遅い`、clean build が犯人かもしれない」と一旦止め、実測で **UITest 86%(617s) / Unit 12% / build 2%** と確定してから着手した（推測は当たっていたが、ビルドが犯人だった可能性も十分あった）。推測ベースで最適化対象を決めると、見当違いの箇所を磨いて時間を溶かす。
- ⚠️ **ローカル `xcodebuild` は Xcode Cloud の proxy にすぎない**。CI wall-clock の実効果は**マージ後の実ビルドでしか確定しない**ので、CI 短縮系 PR は `Closes` でなく `Toward` にし、post-merge 検証チェックリストを PR 本文と issue 本体に残す（View 層リテラルがユニットテストをすり抜けるのと同じ「検証の届かない層」テーマの CI 版）。#48 が実例で、実 Xcode Cloud での「UITest 不実行・wall-clock 短縮」確認が #44 のクローズ条件。

### 利用可能シミュレータの確認
```bash
xcrun simctl list devices available | grep -E "iPhone|iPad"
```
`name=iPhone 17 Pro` は、同じ名前のシミュレータが 5 台あるこの環境で、ときどき「Unable to find a device matching the provided destination specifier」（rc=70、テストは 1 件も走らない）になる（2026-12-02 に 1 回。直前まで同じ指定で通っていた）。出たら上の一覧の ID で `-destination 'platform=iOS Simulator,id=<ID>'` と指定し直す。rc=70 をテストの失敗と読まない

⚠️ **使い捨ての検証（プローブ）を background で走らせるときは、`perl -e 'alarm shift; exec @ARGV' 900 xcodebuild ...` のように時間の上限を付ける**（macOS には `timeout` コマンドが無く、`command not found` で rc=127 になる。上限で止まると rc=142）。2026-12-02 に `requiredRegulatoryFeatures` を呼ぶプローブが、シミュレータにアプリの起動を拒まれた（`RequestDenied`）まま 2 時間半止まり、PO に「タスク時間かかるね」と言われるまで気づかなかった
⚠️ **Simulator を使うプローブは 1 本ずつ流し、始める前に `xcrun simctl list devices booted` と `pgrep -fl xcodebuild` で、別のリポのセッションが Simulator を使っていないかを見る**。2026-12-07 #137 で 2 つの版を同時に流し、別リポのテストとも重なった回に「ポーズに入らない」が 1 回出た。1 本ずつ 15 回流し直すと 0 回だった（テストの揺れだった可能性が高い。原因は未確認）
iPhone 16 系は存在しない環境がある（iPhone 17 系 / iPad Pro が主）。Release ビルドを実機向け (`-destination 'generic/platform=iOS'`) で実行すると Provisioning Profile が必要で失敗するため、検証は基本シミュレータ向けで行うこと。

### SwiftTesting のテスト結果確認
xcodebuild の出力は冗長なので、SwiftTesting の結果は以下の grep で抽出する:
```bash
xcodebuild test ... 2>&1 | grep -iE "Suite.*(started|passed|failed)|Test case .* (passed|failed)"
```
`** TEST SUCCEEDED **` だけ見るとどのテストが走ったか分からないので、テストの実体確認には上記パターン推奨。

⚠️ **件数はログの行でなく、xcresult の集計で数える**（CI の `Summarize results` と同じ数え方）。ログの `Test case '...' passed` 行は、同じテストが 2 回出ることも（#92: 行数 105／実際 103）、並列実行で別の出力に割り込まれて行頭が欠け、grep から漏れることもある（2026-11-28 #103: テスト名で数えると 112／実際 113。`snapshotsAreReachable()` の行が途中から始まっていた）。件数を報告するときは次の形で数える:
```bash
XR=$(grep -oE "/[^ ]+\.xcresult" test.log | tail -1)
xcrun xcresulttool get test-results summary --path "$XR" \
  | python3 -I -c "import json,sys; s=json.load(sys.stdin); print(s['result'], 'passed', s['passedTests'], 'failed', s['failedTests'], 'skipped', s['skippedTests'])"
```

⚠️ **単一テスト指定の「0件 SUCCEEDED」罠**: `-only-testing:BubblePopGameTests/SuiteName/testMethod()` のように**メソッド単位**まで絞ると、ビルドキャッシュ等の都合で**1件も実行されないまま `** TEST SUCCEEDED **`**（vacuous）になることがある。これを RED 確認に使うと「落ちるはずのテストが通った」と誤認する。テストを確実に走らせて RED/GREEN を判定したいときは **suite 単位**（`-only-testing:BubblePopGameTests/SuiteName`）で実行し、上の grep で `Test case '...' (passed|failed)` 行が実際に出力されることを確認すること。

⚠️ **テストで `AVAudioEngine` を起動する経路を作らない**（#92）。CI ではエンジンの起動がオーディオサーバーの RPC タイムアウトで abort し、同じプロセスで動いていた無関係なテストが 46 件まとめて落ちた（手元では再現しなかった）。#97 で `AudioServiceImpl.init()` はエンジンを起動しなくなり（`isEngineRunning` を見るテストで守っている）、ViewModel を作るテストは `SpyAudioService` を渡す。`AudioServiceImpl()` をテストで生成すること自体は問題ない。音などのハードウェアを使うサービスを足すときは、生成しただけでは動き出さない形にし、テスト側で起動している箇所を grep で全数確かめる。

### 効果音（#87）

- 効果音は `app/BubblePopGame/Sfx/*.wav`。素材ではなく `scripts/sounds/make_sfx.py` の計算で作っている（ライセンスの確認が要らない）。音を変えるときは wav を直接いじらず、スクリプトを直して `python3 scripts/sounds/make_sfx.py app/BubblePopGame/Sfx` で作り直す
- 音を足すときは `SoundEffect`（`Services/SoundEffectPlayer.swift`）に種類を足し、`playSFX(name:)` にはその rawValue を渡す。名前が合わないと何も鳴らない（`SoundEffectTests` が、使っている名前と音源の有無を守る。名前を足したらテストの一覧にも足す）
- ⚠️ システムサウンド（`AudioServicesPlaySystemSound`）に戻さない。音量を指定できず、通知音・キーボード音と紛らわしい
- ⚠️ BGM を使わないときのオーディオセッションは `.ambient`。`AVAudioPlayer` は既定の `.soloAmbient` のままだと、効果音 1 つで利用者が聴いている音楽を止める
- 耳で決める音は、Claude には聞けない。候補を鳴らせるページを作って PO に選んでもらう

## アーキテクチャ

### ディレクトリ構造
```
app/BubblePopGame/
├── BubblePopGameApp.swift          # アプリエントリーポイント
├── ContentView.swift               # メインビュー
├── Item.swift                      # SwiftDataモデル（仮）
├── Views/                          # SwiftUIビュー
├── ViewModels/                     # @Observable ViewModels
├── Services/                       # ビジネスロジック（Audio, Effect, Bubble）
├── Models/                         # SwiftDataモデルとCore Data Types
├── Repositories/                   # データアクセス層
└── Assets.xcassets/                # アセット
```

### MVVMアーキテクチャ
- **View層**: SwiftUI Views + Gesture Recognition
- **ViewModel層**: @Observable ViewModels + Business Logic
- **Service層**: Audio, Effect, Game Logic Services  
- **Model層**: SwiftData Models + Core Data Types
- **Repository層**: Data Access & Persistence

## 主要技術スタック
- **UI**: SwiftUI
- **データ永続化**: SwiftData
- **アーキテクチャ**: MVVM with @Observable
- **アニメーション**: Core Animation + SwiftUI
- **音響**: AVAudioEngine
- **テスト**: SwiftTesting
- **触覚フィードバック**: UIKit (UIImpactFeedbackGenerator)

## 開発時の注意点
- SwiftDataモデルは必ず@Modelマクロを使用
- ViewModelには@Observableマクロを適用
- パフォーマンス監視（60FPS維持）を重視
- オブジェクトプールパターンでメモリ効率化
- アクセシビリティ対応を忘れずに実装
- 新規 `.swift` ファイルはフォルダに置くだけでターゲットに自動参加する（本プロジェクトは Xcode 16 の file-system synchronized groups を採用 = `PBXFileSystemSynchronizedRootGroup`）。`project.pbxproj` の手編集は不要。テストファイルも `BubblePopGameTests/` に置けば自動で UnitTest ターゲットに含まれる

### MainActor 隔離

- `@Observable class` で UI から呼ばれるサービスを書く場合は `@MainActor` 付与（特に `effects` などのSwiftUI状態を変更するメソッド）
- 実装側だけ `@MainActor` を付けるとプロトコル適合で Swift 6 警告（`conformance ... crosses into main actor-isolated code`）が出るため、プロトコル側にも合わせて付与するのが本筋
- 既存プロトコルを変えにくい場合は `Task { @MainActor in ... }` でラップする選択肢もあるが、`createPopEffect` のような UI 連動メソッドはレイテンシ的に同期呼び出しが望ましい
- ⚠️ **「見えない警告」の検証**: 本プロジェクトは `SWIFT_VERSION = 5.0` かつ `SWIFT_STRICT_CONCURRENCY` 未設定（= minimal）のため、上記 conformance 警告は**通常ビルドでは surface しない**。`@MainActor` 化のような Swift 6 対応を修正・検証するときは、`xcodebuild build ... SWIFT_STRICT_CONCURRENCY=complete` で before（警告が出る）/ after（消える）を実測すること。通常 config のままだと「修正したつもり」でも検証不能（View レイヤのリテラル revert がテストをすり抜けるのと同じ盲点）

### 描画の速さ（フレームレート）

- ⚠️ **毎フレーム変わる値に `.animation(….repeatForever(…), value:)` を付けない**。終わらないアニメーションが毎フレーム・泡ごとに積み上がり、遊ぶほど描画が遅くなる。`BubbleView` の `value: bubble.animationPhase`（2025-08 からあった 1 行）が原因で、1.1.3 は実機の iPhone 16 Pro でも 28 → 7 → 2.5 回/秒まで落ちていた（#93 / PR #142、2026-12-14。開発版の作りで計測）。ゆらぎのように毎フレーム計算している値は、アニメーションの指定なしでそのまま描く
- ⚠️ **描画が遅いと、ほかの値も一緒にずれる**。残り時間は `Timer` の 0.1 秒の回数で数えているので、30 秒のチャレンジが 34.1 秒かかっていた。`optimizePerformance` は泡を設定の半分（10 個）に減らし、1 フレームごとの減衰（×0.998）も遅く進んでいた。描画を直すと、時間・泡の数・泡の速さが同時に変わる（#142 では泡の速さの下限 12pt/秒を全部の遊び方に付けた）。**描画まわりを直すときは、直す前と後で「更新の回数/秒・泡の数・速さ・チャレンジの実際の秒数」を並べて測る**
- ✅ **「動きが遅い・変」と見えたら、推測の前にゲームの更新の回数を数字で測る**。使い捨ての worktree で `updateGame()` に 1 秒 1 行のログ（回数・泡の数・速さの最小と平均）を足し、仮説は「その 1 行だけ変えた版」と交互に流して確かめる（#93 では「下限が効いていない」と疑ったが、ログで下限は効いていて、原因は fps だった）。実機は `ios-device-check` で `.dev` のアプリとして流し、ログはアプリの `Documents` に書いて `xcrun devicectl device copy from --domain-type appDataContainer` で取り出す（UITest を流すには、worktree の `CI.xctestplan` を Full の中身に差し替える）
- ゲームの更新（`GameViewModel.startGameLoop` の `CADisplayLink`）は 1 秒 60 回までに抑えてある（`BubbleService` が `/60.0` と 1 フレームごとの減衰を前提にしているため。iPad Pro の実機では未確認。経過時間で計算する形は #100）。`startGameLoop`・`startGameTimer` は「止めてから作る」形で、二重に呼ばれても 1 本だけになる
- ⚠️ **実時間を使うテストは、上限だけを見る形にし、直しを外した版で値を出して RED を確かめる**。#142 の更新側のテスト（1 秒あたり 80 回以下）は、直しを外すと 118〜120 回で 3 回とも落ちた。タイマー側のテストは、直した版 0.4〜1.0 秒/秒・外した版 0.8 秒/秒と Mac の負荷でばらつき、区別できなかったので外した。実装役が「RED を見た」と報告しても、値（`#expect` の失敗メッセージ）が無ければ自分で 1 回流す

### SwiftData の取り扱い

- ⚠️ **autosave footgun**: SwiftUI の `.modelContainer(_:)` は `mainContext.autosaveEnabled = true` がデフォルト。`fetchSettings()` 等で取得した context 追跡下の `@Model` インスタンス（例: `GameSettings`）を `obj.prop = ...` と書き換えると、明示的に save しなくても autosave で**永続化される**
- そのため、テスト/デバッグ用の一時的な override（例: `--skip-tutorial` で `isFirstLaunch` を無視する）では、**永続モデルを書き換えず**にローカル変数で判定だけ分岐させること。モデルを mutate すると次回の通常起動にも値が残ってバグになる
- どうしても override 値をモデル経由で渡したい場合は、context 非挿入の detached な `GameSettings()` を作る方式を検討（ただし全フィールド複製の保守コストと、後段で保存経路に乗ると重複 row を作るリスクに注意）
- ✅ **read サイトが多数ある `@Model` 値の一時 override は computed-property override が本命**（上記「局所変数 / detached copy」に続く第3の選択肢）。`gameTime` のように参照箇所が多い（タイマー初期化・ProgressView・スコア記録・難易度計算・リザルト表示など 9 箇所超）値を override するとき、各 read サイトを書き換えるのは保守不能。ViewModel に `effectiveX = overrideX ?? gameSettings.X` の computed property を1つ置き、全 read サイトをそれ経由にする。**本プロジェクトは既に `GameViewModel.effectiveGameTime`（DEBUG の `--game-time=` 起動引数を優先）でこのパターンを採用済み**。テスト可能・副作用ゼロ（永続モデルを mutate しない）・Release ビルドで collapse し、detached copy の全フィールド複製コストも保存経路での重複 row リスクも回避できる
- ⚠️ **`@Model` のデフォルト値を変えたら既存ユーザー移行を別途用意する**。デフォルト値の変更（例 `gameTime 60→30`、#35）は `init()` 経由なので**新規インストールにしか効かない**（既存ユーザーは永続 row の旧値を保持）。既存ユーザーも動かすには 1 回限りの migration を、**全ユーザーが起動時に必ず通る単一チョークポイント**で実行する（ルート View の `.task` 等。設定画面に紐付けると設定を開かない人に発火しない）。二重実行は `UserDefaults` センチネルで防ぎ、**値ベース判定**（旧デフォルト値の row だけ移行）で手動変更したユーザーを尊重する。⚠️ センチネル/完了フラグは **no-op・成功時のみ立て、fetch/save が失敗したら立てずに（`debugLog` して）次回起動で再試行**させる。`defer { setFlag }` を fetch ガードより前に置くと失敗も握り潰し「やった印」だけ立って**永久に未移行**になる（#35 の最終レビューで実際に捕捉した）。`GameTimeDefaultMigration` が実装例（in-memory ModelContainer + 一意 UserDefaults suite でユニットテスト可能）

### View レイヤ修正の検証戦略

- View 内のハードコード値（`60.0` リテラル等）や `EnvironmentValues` の挙動は、ViewModel/Color変換の単体テストではカバーできない（リテラルをrevertしてもテストPASSしてしまう盲点）
- そのため View 層修正は**手動 walk-through が必須**。PR description に「マージ前手動確認チェックリスト」を明記する
- `simctl` には `tap` がないが、**表示の確認は使い捨てのテストで Claude ができる**（2026-11-28 #103 で、チュートリアル 2 枚目の秒数と HUD の「×1.15」を人に渡さず確認した）。テストは scratchpad の `git worktree add --detach` に置き、リポには入れない
  - tap が要る画面（チュートリアルの 2 枚目など）: **アプリを入れていないシミュレータ**を選んで初回起動にし、XCUITest で `accessibilityIdentifier`（例 `tutorialNext`）を tap して `app.screenshot()` と `staticTexts` のラベルを書き出す。UITest は `-testPlan Full` で流す。いつも使うシミュレータの記録を消さないために、アプリの削除はしない
  - ⚠️ **起動直後の最初のタップは、アプリに届かないことがある**（2026-12-06 #94: XCUITest の 1 回目の `tutorialNext` の tap がアプリのログに出ず、直す前の版でも同じだった）。「N 回押せば練習の画面」と回数で進めず、目的の画面に着いたこと（例: `tutorialNext` が押せなくなる）を確かめてから試す。着いたかを見ずに進めると、手前の画面のまま「押せる」を読み、直した版の失敗と取り違える。比べるときは、直す前の版（`git worktree add --detach … origin/main`）にも同じプローブを流す
  - ⚠️ **「前からある不具合か」を確かめるときは、比べる相手を配信中のタグ（例 `v1.1.2`）にする**。直す PR の 1 つ前の commit（`10173ab^` など）は、配信後に入った変更を含んでいて「利用者が今持っている版」と同じとは限らない（2026-12-07 #137: `10173ab^` で比べた後に advisor に指摘され、`v1.1.2` で流し直した。結論は同じで、ポーズより先にタップ扱いになったのは v1.1.2 で 15/15）
  - ViewModel の値で決まる表示（HUD の倍率など）: ホスト付きのユニットテストで ViewModel に値を入れ、`ImageRenderer(content: GameView(viewModel:))` で PNG に書き出す
  - 耳で聞く音・実機でしか出ない差は、これでは確かめられない（TestFlight か `ios-device-check`）
  - **Release でしか出ない差**（本番の ID・`#if DEBUG` の外の値）は、Release 構成の UITest で確かめる。ユニットテストは DEBUG 専用のメンバー（`debugGameTimeOverride` など）を使うので Release ではコンパイルできず、`ENABLE_TESTABILITY=YES` を足しても通らない。使い捨ての worktree で `BubblePopGameTests/*.swift` を外し、空のテスト 1 件だけにしてから `-configuration Release -testPlan Full` で流す。Release は `--skip-tutorial` を読まないので、初回のチュートリアルは「スキップ」を押して抜ける（2026-12-01 #107: 広告のアプリ ID が空の Release が起動 2.6 秒で落ちるのを、これで見つけた）
- 永続化された GameSettings は SwiftData なので `UserDefaults trick`（`xcrun simctl spawn ... defaults write`）が効かない点に注意
- 起動確認では、**確かめたい機能が動く画面まで届くか**を先に決める。BGM のようにメニュー画面で鳴る機能は、初回起動のチュートリアルで止まった screenshot では確かめたことにならない。DEBUG 起動引数（`--skip-tutorial`、`--screenshot=<画面>`）で目的の画面へ直行させる（#92）
- 永続化フラグ（`isFirstLaunch` 等）で初期化フローが分岐する場合、手動 walk-through は「初回起動」「2回目以降」の両経路を必ず検証する。Tutorial を経由するかどうかで `updateScreenBounds` のような重要な副作用がスキップされ、本番バグの温床になる
- `guard` で前提条件を弾く修正を入れるときは、その前提条件を供給するコード（例: `screenBounds` をセットする `onAppear`）が、ガードを通過する全ての到達経路で確実に走るかを必ず洗い出す。コメントに「X で供給される」と書くだけでは、X が一部経路でしか実行されないと永続デッドロックになる
- ⚠️ **`screenBounds == .zero` は本番化済みの systemic fault**（#23 起動不能 / #24 チュートリアルバブル不可視で実際に TestFlight に出た）。共有 `gameViewModel.screenBounds` は LaunchScreen→ContentView のアニメ遷移中に供給を取りこぼし `.zero` になりうる。対処は「供給を待つ」だけでなく次の3点:
  1. `updateScreenBounds` は `.zero`/不正サイズを無視し、有効値を上書きしない
  2. `startGame` は `.zero` で early-return（永久デッドロック）せず保留し、サイズ到達時に自動開始する（deferred-start）
  3. **View 固有の座標計算は共有 screenBounds でなく、その View 自身の `geometry.size` を使う**（例: TutorialView の練習バブル配置）
- ⚠️ **検証後の cleanup を忘れない**: `xcrun simctl launch` でアプリを起動して screenshot を撮ったら、検証完了後に必ず `xcrun simctl terminate <SIM> <BUNDLE>`（必要なら `xcrun simctl shutdown <SIM>`）で停止する。本アプリは BGM がデフォルト ON（`bgmEnabled = true`）でメニュー画面で自動再生されるため、起動しっぱなしにすると裏で音楽が鳴り続ける。**音声を持つアプリの検証では terminate を特に徹底する**
- ⚠️ **「このブランチで悪くなった（後退）」と書く前に、同じ条件の main（か配信中のタグ）を撮る**。#93 では、大きい文字でメニューの文字が切れるのを「このブランチで入った後退」と書いた後で main を撮り、main でも「ゲーム…」「ハイス…」と切れていたと分かって訂正した（2026-12-13）
- バグ報告 issue の screenshot は一次証拠。**public repo なら `curl -L <github user-attachments の画像URL> -o /tmp/x.png` でダウンロード → Read で直接解析**できる（`gh issue view --json body` では `![image](...)` の URL は取れても画像本文は得られない）。タイトルだけで原因を推測せず、必ず画像を見ること（#23/#24 は画像で「メニュー停止」「練習バブル不可視」と即断定できた）

### タッチの受け口（SwiftUI）

- ⚠️ **ジェスチャは画面全体でなく、遊ぶ場所の層（背景・泡・パーティクル）だけに付ける**。画面全体に付けると、上に重ねた HUD やボタンの帯に触れたタッチも泡をたたいた扱いになり、連鎖が切れる（#137、2026-12-12）。HUD は別の層にして、帯がタッチを受け止める形にする。HUD の下を通る泡は割れなくなるので、挙動の変化として PR に書き PO に確かめる
- ⚠️ **背景を画面の端まで広げるときは、タッチを受けない別の層にする**。タッチを受ける層の中の背景をそのまま広げると、画面の上下の端に触れたタッチまで空振りに数えられた（直す前は 0、広げた版は上 5/5・下 7/7。2026-12-28）
- ⚠️ **`ViewThatFits` で並びを切り替えるときは、縮む部品（スライダーなど）に最小の幅を付ける**。いくらでも縮む部品は「収まる」と判定され、SE の英語でスライダーが 122pt から 45pt になった。文字切れだけでなく、同じ行の部品の幅も直す前後で測る（PR #159、2026-12-27）
- ✅ **タッチの直しは、直す前と後で 2 つの回数を並べて数える**: 「ボタンより先にたたいた扱いになった回数」と「遊ぶ場所の泡が今までどおり割れた回数」。片方だけだと、塞ぎすぎて遊べなくなる後退を見逃す（2026-12-12）

### 広告（AdMob・UMP）

- ⚠️ **Google Mobile Ads SDK 13.13 は、`GADApplicationIdentifier` が空だと start を呼ばなくても起動時に落ちる**。Release のアプリ ID は AdMob の本番の値にし、空にしてよいのはユニット ID だけ（空なら広告を出さない）。`ReleaseAdIdentifierTests` が pbxproj を読んで守っている（2026-12-01 #107）。Xcode Cloud のテスト用マシンにはリポのファイルが無いので、そこでは `.enabled(if:)` で飛ばす（#116。読もうとして Test - iOS が落ち、1.1.3 が 1 日 TestFlight に届かなかった）。**テストからリポのファイル（`#filePath` から辿るパス）を読むときは、Xcode Cloud では読めない前提で書く**
- ✅ **規制地域（テキサス州法 SB 2420 など）では広告を start しない**（#115、2026-12-02 の PO の判断）。`RegulatoryCheck` が `requiredRegulatoryFeatures`（iOS 26.4 以上）を読み、1 つ以上なら UMP にも問い合わせない。判定できない（26.4 未満・エラー）ときは出す。設計は `docs/superpowers/specs/2026-12-02-regulated-region-no-ads-design.md`
- ⚠️ **アプリに entitlement（`app/BubblePopGame.entitlements`、Declared Age Range）が入った**。App ID への capability の追加は 2026-12-02 に Apple Developer の画面で行った（Xcode Cloud の build 64 で署名から TestFlight まで成功）
  - シミュレータ向けのビルドは ad-hoc 署名なので、`codesign -d --entitlements -` には何も出ない。入ったかは `strings -a <App>.app/<App> | grep -A1 declared-age-range` か、`Intermediates.noindex/.../BubblePopGame.app-Simulated.xcent` で確かめる
  - entitlement 入りのアプリを実機向けにビルドするには、Xcode の Settings > Accounts にサインインが要る（無いと `No Accounts` と「profile doesn't include the Declared Age Range capability」で止まる）。2026-12-02 に PO がサインインし、`ios-device-check` で iPhone 16 Pro（iOS 27.2.1）の判定が `notRegulated` を返す（エラーにも異常終了にもならない）ことを確かめた
  - 判定の結果とエラーは `Logger`（subsystem `com.asapapalab.BubblePopGame`、category `RegulatoryCheck`）で Release でも端末に残る。実機の確認は Mac の Console で読む
- ⚠️ **広告 SDK と UMP は、本番の ID で一度は動かす**。Google のサンプル ID にはアカウント側の設定が揃っているので、不足が隠れる。本番のアプリ ID では、AdMob の「欧州の規制」にメッセージが無いと、UMP は日本でも EEA でも `Code=4（no form(s) configured）` を返した（2026-12-01、メッセージを公開して解消）。確かめ方は、使い捨ての worktree で UMP を呼ぶテストを書き、`GAD_APPLICATION_IDENTIFIER=<本番 ID>` をコマンドラインで渡して流す
- 子ども向けなので、UMP は全員に `isTaggedForUnderAgeOfConsent = true` を付け、同意画面を出さない（PO 判断。タグありなら `canRequestAds` は true・「同意を変える」入口は不要、を本番 ID で確認）。設計は `docs/superpowers/specs/2026-12-01-admob-banner-design.md` と `…-ump-under-age-design.md`

### Swift の幾何計算

- ⚠️ **`CGRect.width` / `height` は、負のサイズを渡すと絶対値に正規化して返す**。サイズ 0 以下の境界ケース（狭い画面で生成範囲が逆転する等）を扱う計算では `rect.width` を使わず、元の `size.width` を直接使う（#85 / PR #90 の `BubbleSpawnArea`）

### UI テスト設計

- XCUITest の predicate（例: `CONTAINS '0' OR CONTAINS '1'`）は、意図しない他の UI 要素（時間表示の「60 秒」等）にも偽陽性マッチして検証が空転する。スコア／タイマー等の同種数値要素が画面に共存するときは accessibilityIdentifier で厳密に特定する
- ⚠️ **`runsForEachTargetApplicationUIConfiguration = true` は UITest を対象 UI 構成数だけ黙って乗算する**。#44 では 11→39 ケースに膨張し数百秒級の無駄が出ていた。実行ログのケース数が定義数より明らかに多い／UITest 数が想定より多いときはこれを疑う。テストプランの設定で false にすると per-config 反復が止まる

### ローカライズの検証戦略

- accessibility ラベル等、**スクショ/目視に映らないローカライズ文字列**を追加したら、「全新規キーが ja/en/Base の全ファイルに存在する」＋「3 ファイルのキー集合が一致する」ことを assert するユニットテストで守る。キー欠落・ロケール漏れは `simctl` の no-tap 検証や目視をすり抜けるため、テストで大声で検出させる（関連スキル: `xcstrings-bulk-update` / `xcstrings-plural-variations`）。**本プロジェクトには既に `LocalizationKeysTests`（必須キー存在＋ ja/en/Base パリティ）がある**ので、キー追加/削除時はこれが守る（1 ロケールだけ消し忘れるとパリティテストが落ちる）
- ⚠️ **`String(format:)` の書式指定子と引数型の不一致は実行時に黙って壊れる**。`seconds_format = "%d秒"`（整数書式）に **Double** を渡すと 0／不正値になる（#37「Play Time 0 sec」の実際の原因。`SettingsView` は `Int(...)` キャスト済みだが `GameOverView` は Double を渡していた）。同じ format キーを複数箇所で使うと、片方が `Int(...)`・片方が Double で挙動が割れて目視をすり抜ける。format 系は型を揃え、計算は **testable な computed property（`Int` 返し等）に切り出してユニットテストで守る**（例: `GameViewModel.elapsedPlaySeconds`）

### App Store 提出・スクショ検証

- ✅ **simctl 自動スクショの上限は「起動画面のみ」ではない**。`#if DEBUG` 限定の起動引数で目的の `gameState` へ直行＋サンプルデータ注入すれば、ゲーム中／リザルト／設定など **tap 遷移が要る "売り" の画面も tap なしで全自動キャプチャ**できる。本プロジェクトは `--screenshot=<画面>` を実装済み（#43）。App Store スクショはこの DEBUG ナビ＋ Pillow 合成（`scripts/screenshots/compose_screenshots.py`、Hiragino フォント）で全自動生成できる。`simctl` に `tap` が無い制約は、DEBUG 起動引数で「画面遷移そのものを引数化」すれば回避できる（[[ios-simulator-app-verification]] の no-tap 検証の発展形）
- ⚠️ **App Store スクショは `TARGETED_DEVICE_FAMILY` の全デバイスファミリ分が提出必須**。本プロジェクトは `"1,2"`（iPhone+iPad）なので、iPhone 6.9" だけでなく **iPad 13" のスクショも必須**（iPhone 分だけ用意すると審査で不足扱い）。撮影機シミュレータの実寸は必須解像度と一致不要で、合成時にデバイス枠内へスケール配置すればよい
- ✅ **ASC 提出フィールド（説明文・キーワード・サブタイトル等）の単一ソースは `docs/app-store-metadata.md`**。コードと乖離した旧マーケ／分析 docs（旧リリース計画等）は削除済みなので、提出情報はこのファイルだけを最新化・参照する
- ✅ **メタデータだけを ASC に投入する fastlane 経路が整備済み（#46/#51, skill: `asc-metadata-delivery`）**。バイナリは Xcode Cloud 所有のまま `skip_binary_upload:true` で What's New / marketing URL 等だけを editable バージョンに stage する（提出は ASC UI で人間が実行=`submit_for_review:false`）。認証は **fastlane 標準の `APP_STORE_CONNECT_API_KEY_PATH`（API Key JSON のパス）1 変数に統一する**。カスタム env を作ると Fastfile の helper でしか読まれず、bare CLI（`fastlane deliver download_metadata`）や precheck が読まないため download/upload/precheck で認証が割れる。`fastlane/.env` は起動時に自動ロードされるので 1 変数で全コマンドが認証される。⚠️ **必ず download → edit → upload → precheck → 人間 submit の順**。download を飛ばして upload すると live の説明文/キーワードを空で**上書き破壊**する。手順の単一ソースは `fastlane/SETUP.md`
- ⚠️ **fastlane/CLI のフラグは推測で書かず必ず `--help` で実在検証してから使う**。`--api_key_id` / `--api_issuer` は deliver CLI に**存在しない**（CLI の API Key 認証は `--api_key_path`(JSON) か `--api_key`(hash) のみ）。推測でフラグを SETUP 手順に書いて download コマンドを壊しかけた実績あり。`fastlane lanes` で lane が認識される＝**parse-verified ≠ run-verified**（lane が見える≠実行が通る）
- ⚠️ **ASC 提出の「宿題」＝外部依存タスク（marketing URL の付け替え等）は memory だけでなく、提出時に必ず開くリリース doc のチェックリストにも転記する**。memory にしか無いと提出フローのドキュメント（`docs/RELEASE_v1.1.md` 等）から見えず抜け落ちる（実際に marketing URL 修正項目が RELEASE doc のチェックリストに載っておらず穴になっていた／advisor が捕捉）
- ⚠️ **ASC API の `403 FORBIDDEN.REQUIRED_AGREEMENTS_MISSING_OR_EXPIRED` は実装バグではなく Apple 規約の再同意待ち**。fastlane・直接 API を問わず**全エンドポイントが同時に**塞がる。ユーザーに ASC の Business ページで同意を依頼する。同意後も反映まで数分かかり、**エンドポイントごとに反映タイミングがズレる**ため、単発チェックでなく数分間バックグラウンドでリトライすること（2026-08-28 実例）
- ⚠️ **`fastlane deliver download_metadata` が HTTP を 1 本も発行せず silent exit 0 する環境故障が起きうる**（brew upgrade / `--verbose` / sandbox 無効化でも再現。同じ認証の `precheck` は正常＝`deliver` 固有）。この症状なら深追いせず、変更フィールドが少なければ **ASC API（`appStoreVersionLocalizations` 等）への直接 PATCH にフォールバック**する方が安全（送らないフィールドに触れない）
- ✅ **ASC 申請準備の本線は Chrome 経由の skill `asc-submission-prep`（#53）**。Claude が API Key を読む操作は auto mode で拒否されるため、ログイン済みブラウザで読み取り → 差分表 → 一括 OK → 書き込み → 読み戻し、の順で進める。提出ボタンは人が押す
- ✅ **確認作業をユーザーに頼む前に、ログイン済みの Chrome で自分で読み取れないか試す**。ASC のワークフロー設定やビルド一覧は読み取りだけで確認できる。ユーザーに頼むのは、書き込み・提出ボタン・認証情報の操作か、読み取る手段がないものだけにする（2026-10-17: 「自分で確認できない？」と聞き返されて手戻り 1 回）
  - マージ前後で状態を比べる検証は「マージ前の値を記録 → マージ → 待つ → マージ後の値を記録」を 1 セットで自分で実行し、結果を PR コメントに残す
  - ASC がログアウトしていたら、読み取りを始める時点でログインを頼む（Step 0 で `/login` に飛ぶかを確かめておく）
- ⚠️ **プロモーション用テキストはバージョン単位の値で、新しいバージョンでは空になっていることがある**（v1.1 で ja/en とも空だった）。前のバージョンから引き継がれている前提にせず、申請前に毎回読む
- ⚠️ **説明文の doc と live の差を「体裁の違い」で片付けない**。v1.1 では体裁の差（`【】`・`•`）に紛れて「制限時間 15 秒〜」という事実の誤り（コードは `30...180`）が live に残っていた。中身の差はコードを grep して、どちらが正しいかを確かめる（体裁の差は #54 で live を正本にして doc に取り込んだ）。✅ 一致しているかは目視でなく SHA-256 で確認する。ブラウザ側は `javascript_tool` で `[name=description]` の値を `crypto.subtle.digest('SHA-256', …)` に通し、doc 側はコードブロックを抜き出して同じく SHA-256 を取って比べる（#54/#60 で実施。1 文字の差も検出できる）
- ⚠️ **リリースタグは提出したビルドのビルド元 commit に打つ**。Xcode Cloud の手動ビルドは、ビルドした時点の main の commit を使う（v1.1 build 46 = `03e7ca3`）。その後の docs PR マージで main の先頭はずれるため、`git tag -a v1.1 03e7ca3` のように commit を明示する
  - 付け先を、リポの `CURRENT_PROJECT_VERSION` から逆算しない。Xcode Cloud が振る build 番号とは毎回ずれる（1.1.5 はリポが 75・ASC が 78）。ASC のビルド一覧の「最終コミット」か、リリース手順書に書いたビルド元の commit で決める（2026-12-28）
- ⚠️ **審査を通ってタグを打ったら、同じ日のうちに `MARKETING_VERSION` を次のパッチに上げる PR を出す**。Xcode Cloud の `Default` ワークフローは main の変更でアーカイブ → ASC へアップロードするため、据え置くと docs だけの PR のマージでも承認済みバージョンのビルドが作られ、ITMS-90186 / 90062 の却下メールが届く（#58: v1.1 承認後に PR #56 のマージで build 48 が却下された）。あわせて開始条件の「ファイルとフォルダ」を `app/` 配下に限定する（2026-10-17 に `/app/` で設定済み。入力欄は `/` から始まるので、続けて `app/` と入力する。末尾の `/` は、リポ直下の `app-icon-designer.html`・`app-store-assets/` と前方一致させないために付けた。前方一致になるかどうかは未検証）。✅ この設定のあと、docs だけの PR #60・#62 をマージしても新しいビルドは起動しなかった（2026-10-17、最新は build 49 のまま）。2026-11-08 にも ASC で開始条件が残っていることを確かめ、docs だけの PR を 3 回マージしてもビルドは起動しなかった。順番は「開始条件を絞る → バージョンを上げる PR（#59）をマージ → docs PR をマージ」で、#59 の build 49 は 1.1.1 として受理され、ITMS-90186 のメールは 0 通だった。⚠️ 前方一致でリポ直下の `app-icon-designer.html`・`app-store-assets/` だけに触れる PR が起動してしまうかは、まだ確かめていない。**docs だけの PR をマージする前に、この設定が残っているかを ASC で確認する**（2026-10-18 は設定ページを読む代わりに、docs だけの PR を**アプリの PR より先に**マージし、Xcode Cloud のビルド一覧の「最終コミット」にその PR が出てこないことで確認した。設定ページの「Leave site?」も避けられる）（ワークフロー設定ページは読むだけでも、離れるときに「Leave site?」が出ることがある。確認には別のタブを使う）。手順と他アプリの事例は skill `release-version-bump-check`。物差し: リリースの間に届く ITMS-90186 のメールが 0 通
- ⚠️ **`app/` を変えた PR をマージしたら、Xcode Cloud のビルド一覧（main / Default）で、そのマージのビルドが起動したかを見る**。2026-11-28 の #106 は `app/` を変えたのにビルドが 1 本も起動せず（取り消された分も無し、原因は未確認）、TestFlight の最新に #106 の修正が入っていなかった。前回の報告で「build 59 ができる見込み」と書いていたが外れた。一覧の「最終コミット」にそのマージが出ていなければ、次の `app/` のマージを待つか、手動でビルドを始める（書き込みなので PO の OK の後）。⚠️ **起動したかだけでなく、そのビルドの概要で Test - iOS・Archive - iOS・ポストアクション「TestFlight 内部テスト - iOS」の 3 つが「成功」になるまで見届け、結果を issue に書く**。2026-12-01 の #110・#111 は build 61・62 が起動したところで止めて、Test - iOS の失敗（#116）に 1 日気づかず、1.1.3 が TestFlight に届いていなかった（ビルドの「使用状況」は約 5 分だが、「継続時間」は 20 分かかることがある。build 65 は継続 20 分・使用 5 分で、差の内訳は未確認。20 分を待たずに「止まった」と決めない）。物差し: 2026-12-09 までの `app/` のマージで、TestFlight に届かなかったのに気づかなかった件数 0。✅ Test・Archive の成否だけなら、ASC にログインしなくても `gh api repos/es0612/BubblePopGame/commits/<マージの SHA>/check-runs` で読める（2026-12-14、PR #142）。ポストアクション（TestFlight 内部テスト）とビルド番号は、別リポ automation-loop の `asc/status.md`（3 時間ごと。急ぐときは `asc` ワークフローを手動で流す）で読める（2026-12-24、build 74・75 で確認）。ASC の画面を開くのは、そこで分からないときと書き込みのときだけでよい。ビルド一覧の URL は `/teams/<チームの ID>/apps/<アプリの ID>/ci/builds`（チームなしの URL は白紙のままだった）
- ⚠️ **API Key 認証の `fastlane precheck` は IAP チェック非対応**。IAP を持たないアプリでも `--include_in_app_purchases false` を付けないとエラーになるので、API Key 運用時は常時付与する
- ⚠️ **自動撮影のスクショは、合成の前に生の画像を全枚並べて見る**。上部中央に黒い楕円が写る画像が混ざることがあり、1.1.4 では iPhone の en の 3 枚だけに写った（2026-12-20、原因は未確認）。撮る前に音の鳴る別のアプリが動いていないかを見て、撮った後は楕円が出る位置の画素が黒くないかを数値で確かめ、黒ければ撮り直す
- ✅ **ASC の文と版の作成はクラウドのセッションからでもできるが、画像の差し替えは Mac の Remote Control の Chrome（`file_upload`）で行う**（2026-12-20）。クラウドのスレッドのブラウザには手元のファイルを渡す道具がない。ASC は保存の直後にサインインが切れることがあるので、保存のたびに再読み込みして値を読み戻してから次へ進む

### Git運用

- `main` には直接コミットしない。`feature/issue-N-pr-X-<topic>` のような名前で feature branch を切る
- ⚠️ **スタックPR のマージ順の罠**: base が別 feature ブランチのスタックPR（`#B` の base=`feature/A`）は、`#A` を先に main へマージした後で `#B` をマージすると、**main でなく中間ブランチ（feature/A）に入り、コードが main に到達しない**（GitHub 上は "merged" 表示でも）。実際に #26/#27 がこれで #19/#20 を main 未着地にし、re-land 2 PR（#29/#30）の手戻りが発生した。→ **独立に並行する変更は base=main で切る**（同一ファイルを触っても 3-way merge で大抵解決）。どうしてもスタックする場合は下から順にマージし、各PRの base（マージ先）を必ず確認する
- `build/` と `DerivedData/` は `.gitignore` 済み（`xcodebuild -derivedDataPath build/DerivedData` 利用時の生成物）
- PR タイトルは `fix:` / `feat:` / `chore:` プレフィックス、本文に Test plan の手動確認チェックリストを含める
- ⚠️ **グローバル skill（`~/.claude/skills/*/SKILL.md`）は複数リポ（BubblePopGame / OtetsudaiCoin / LeafTimer 等）で共有している**。編集前に更新日時と他リポのセッションが動いていないかを確認し、同時に編集している可能性があれば編集を見送って Issue に切り出す（#57: `asc-submission-prep` の SKILL.md が同じ日の朝に別リポのセッションで書き換えられていたため、Issue 化だけにした）
- ⚠️ **Issue のクローズ条件に、他リポでの実走回数・手直し回数のような数値を入れるときは、その数値がどのリポでも実際に記録されているかを条件を決める時点で確認する**。記録がないとクローズ時に測れない（#53 の「手直し回数」はどのリポにもログがなく、測れないままクローズした）
- ⚠️ **夜間の自動処理など、人が書いていない PR は、マージ前に手元で関連テストを必ず 1 回走らせる**。#90（夜間の自動処理が作った PR）には、一度も実行されていない、実際に落ちるテストが入っていた（自動処理の環境ではビルド・テストを動かせなかった）
- ⚠️ **自動処理が `needs-human` を付けた Issue は、PR 本文に `Closes #N` / `Fixes #N` を書かず `Refs #N` にする**。人の判断が残っているので、`Closes` だとマージと同時に Issue が閉じて判断待ちが見えなくなる（#85 / PR #90）

## セッション終了時の振り返り運用

開発を進めるほどフローが洗練されていく「複利」を生む仕組み:

- **`session-retrospective` skill**（グローバル）が用意されている。ユーザーが「終わり」「お疲れ」「振り返って」等を発話すると自動発動
- **Stop hook**（`.claude/hooks/stop-retrospective-reminder.sh`、`.claude/settings.local.json` で登録）が、直近2時間でコミット3件以上 かつ 最終リマインドから1時間以上経過時に「振り返りませんか?」とリマインド
- 振り返り skill は、セッション中の学びを以下に振り分けて反映:
  - **プロジェクト知識** → CLAUDE.md（このファイル）に追記
  - **未完了/別途対応事項** → GitHub Issue 化（`gh issue create`）
  - **ユーザー嗜好** → memory に保存
- これを継続することで、次セッションは前回の学びを最初から踏まえて動ける（同じ罠を踏まない／同じ手順を3回繰り返さない）

⚠️ **stateファイル** `.claude/.last-retrospective-reminder` は `.gitignore` 対象（hookが書き込むタイムスタンプ）

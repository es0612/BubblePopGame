# 規制地域では広告を start しない（#115）＋ UMP の後回し 3 件（#114）実装計画

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 最初のバナーで広告を start する前に規制の有無を判定し、規制があれば UMP も広告も呼ばない。あわせて、UMP の完了が来ないときのタイムアウト、呼ばれる順番のテスト、古いコメントの修正（#114）を入れる。

**Architecture:** 判定は `RegulatoryCheck`（新しいファイル）に置き、結果を `RegulatoryStatus`（規制あり／なし／不明）に写す。`AdStarter.makeStart` に「判定」と「タイムアウト」を差し込み、本物の API は `AdStarter.shared` だけがつなぐ。ユニットテストは偽物を渡し、本物の API も UMP も呼ばない。

**Tech Stack:** Swift 5 / SwiftUI、DeclaredAgeRange（iOS 26.4 以上の `requiredRegulatoryFeatures`）、Google Mobile Ads 13.13 + UMP、Swift Testing。

**Spec:** `docs/superpowers/specs/2026-12-02-regulated-region-no-ads-design.md`

## Global Constraints

- 配信先の下限は `IPHONEOS_DEPLOYMENT_TARGET = 17.0` のまま。DeclaredAgeRange の呼び出しは `if #available(iOS 26.4, *)` の中だけ
- 判定できない（26.4 未満・エラー）ときは、今までどおり広告を出す（PO の r2-q2）
- 規制あり（`requiredRegulatoryFeatures` が 1 つ以上）なら、UMP にも問い合わせず、広告も start しない。どの種類かは見ない
- 誰にもダイアログを出さない。年齢の問い合わせ（`requestAgeRange`）・保護者への承認・iCloud KVS は作らない
- 判定結果は保存しない（バナーを開くたび、読み込めていなければ判定し直す）
- UMP には今までどおり `isTaggedForUnderAgeOfConsent = true` を付ける
- ユニットテストから本物の `AgeRangeService`・`ConsentInformation`・`MobileAds.shared` を呼ばない
- PR 本文は `Refs #115` `Refs #114`（Xcode Cloud の署名と実機の機内モードは、マージ後でないと確かめられない）

## Review Focus

1. **entitlement が無く判定がエラーになる** → 「不明」に倒れて、規制地域でも黙って広告が出る。テストでは捕まえられないので、Task 1 で署名済みのアプリに entitlement が入っていることを `codesign` で確かめ、Task 4 で実機の判定結果をログで読む
2. **タイムアウトの後に UMP の完了が遅れて届く** → 広告の start も完了も、2 回目は起きてはいけない（Task 3 `lateConsentAfterTimeoutIsIgnored`）
3. **判定の完了がタイムアウトより遅い** → その後に UMP へ問い合わせてはいけない（Task 3 `lateRegulationAfterTimeoutSkipsConsent`）
4. **規制ありで止まった後、次にバナーを開く** → もう一度判定する（Task 3 `regulatedIsCheckedAgainOnNextOpen`）
5. **完了の後にタイムアウトが発火する** → 何も起きない（Task 3 `timeoutAfterCompletionDoesNothing`）

---

### Task 1: Declared Age Range の entitlement を足す（PO の OK の後）

> App ID に capability が付くのは、Apple の開発者アカウントへの書き込み。PO の OK をもらってから始める。

**Files:**
- Create: `app/BubblePopGame.entitlements`（同期フォルダ `app/BubblePopGame/` の外に置き、リソースとしてバンドルに入らないようにする）
- Modify: `app/BubblePopGame.xcodeproj/project.pbxproj`（アプリターゲットの Debug と Release の 2 つの XCBuildConfiguration）

**Interfaces:**
- Produces: 署名済みのアプリに `com.apple.developer.declared-age-range = true`

- [ ] **Step 1:** `app/BubblePopGame.entitlements` を作る。中身は plist で、キー `com.apple.developer.declared-age-range` に `<true/>`
- [ ] **Step 2:** アプリターゲット（`PRODUCT_BUNDLE_IDENTIFIER = com.asapapalab.BubblePopGame;` を含む 2 つのブロック）に `CODE_SIGN_ENTITLEMENTS = BubblePopGame.entitlements;` を足す。テストターゲットには足さない
- [ ] **Step 3:** シミュレータ向けにビルドし、entitlement が入ったことを確かめる

Run:
```bash
xcodebuild build -project app/BubblePopGame.xcodeproj -scheme BubblePopGame -configuration Debug -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -derivedDataPath build/DerivedData 2>&1 | tail -3
codesign -d --entitlements - build/DerivedData/Build/Products/Debug-iphonesimulator/BubblePopGame.app 2>&1 | grep -A1 declared-age-range
```
Expected: `** BUILD SUCCEEDED **` と、`declared-age-range` の行に true

- [ ] **Step 4:** `git diff app/BubblePopGame.xcodeproj/project.pbxproj | cat -e` で、足した 2 行だけが差分であることを確かめる
- [ ] **Step 5:** Commit（`app/BubblePopGame.entitlements` と pbxproj をパスで stage）

### Task 2: 規制の判定 `RegulatoryCheck`

**Files:**
- Create: `app/BubblePopGame/Services/RegulatoryCheck.swift`
- Test: `app/BubblePopGameTests/RegulatoryCheckTests.swift`

**Interfaces:**
- Produces:
  - `enum RegulatoryStatus: Equatable { case regulated, notRegulated, unknown }`
  - `RegulatoryStatus.blocksAds: Bool`（`regulated` だけ true）
  - `enum RegulatoryCheck`
    - `static func status(featureCount: Int?) -> RegulatoryStatus`（nil → unknown、0 → notRegulated、1 以上 → regulated）
    - `@MainActor static func current(completion: @escaping (RegulatoryStatus) -> Void)`：26.4 以上なら `AgeRangeService.shared.requiredRegulatoryFeatures` を読んで `status(featureCount:)` に通す。26.4 未満と、throw したときは `.unknown`。完了はメインアクターで呼ぶ。結果とエラーを `debugLog` に出す（Review Focus 1 を実機のログで読むため）

- [ ] **Step 1: 失敗するテストを書く**

```swift
@Suite("規制の判定 (#115)")
struct RegulatoryCheckTests {
    @Test("判定できない（nil）は unknown で、広告を止めない")
    func unknownDoesNotBlock() {
        #expect(RegulatoryCheck.status(featureCount: nil) == .unknown)
        #expect(RegulatoryStatus.unknown.blocksAds == false)
    }
    @Test("規制が 0 件なら notRegulated で、広告を止めない")
    func emptyDoesNotBlock() {
        #expect(RegulatoryCheck.status(featureCount: 0) == .notRegulated)
        #expect(RegulatoryStatus.notRegulated.blocksAds == false)
    }
    @Test("規制が 1 件以上なら regulated で、広告を止める", arguments: [1, 3])
    func anyFeatureBlocks(count: Int) {
        #expect(RegulatoryCheck.status(featureCount: count) == .regulated)
        #expect(RegulatoryStatus.regulated.blocksAds == true)
    }
}
```

- [ ] **Step 2:** suite 単位で走らせて落ちる（コンパイルエラー）ことを確かめる

Run: `xcodebuild test -project app/BubblePopGame.xcodeproj -scheme BubblePopGame -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:BubblePopGameTests/RegulatoryCheckTests 2>&1 | grep -E "error:|TEST (SUCCEEDED|FAILED)"`
Expected: `cannot find 'RegulatoryCheck'` などの error

- [ ] **Step 3:** `RegulatoryCheck.swift` を書く。`import DeclaredAgeRange`。本物の呼び出しは `Task { @MainActor in ... }` の中で `try await`
- [ ] **Step 4:** 同じコマンドで、`Test case` の行が 4 件 passed になることを確かめる
- [ ] **Step 5:** Commit

### Task 3: `AdStarter.makeStart` に判定とタイムアウトを入れる（#114 の順番テスト・コメントも）

**Files:**
- Modify: `app/BubblePopGame/Services/AdStarter.swift`（`makeStart`・`shared`・冒頭のコメント）
- Modify: `app/BubblePopGame/Views/Components/BannerAdView.swift:9`（コメント）
- Test: `app/BubblePopGameTests/AdConfigurationTests.swift`（`AdStarterTests`）

**Interfaces:**
- Consumes: `RegulatoryStatus`、`RegulatoryStatus.blocksAds`、`RegulatoryCheck.current(completion:)`（Task 2）
- Produces:

```swift
static let startTimeout: TimeInterval = 10

static func makeStart(
    checkRegulation: @escaping (_ done: @escaping (RegulatoryStatus) -> Void) -> Void,
    requestConsent: @escaping (_ underAge: Bool, _ done: @escaping (Bool) -> Void) -> Void,
    startAds: @escaping () -> Void,
    scheduleTimeout: @escaping (_ seconds: TimeInterval, _ fire: @escaping () -> Void) -> Void
) -> Start
```

動き: start が呼ばれたら、まず `scheduleTimeout(startTimeout, …)` を仕掛け、次に `checkRegulation`。`blocksAds` なら `done(false)`。そうでなければ `requestConsent(true)` → 許可なら `startAds()` → `done(true)`。タイムアウト・判定・UMP のうち、最初に結果を出したものだけが `done` を呼び、それ以降に届いたものは何もしない（`startAds` も `requestConsent` も呼ばない）。タイムアウトは判定と UMP の両方をまとめて見る（判定が止まった場合も守るため。設計書の「UMP のタイムアウト」を広げた Claude の判断）。`shared` は `checkRegulation: RegulatoryCheck.current`、`scheduleTimeout` は `DispatchQueue.main.asyncAfter` でつなぐ。

- [ ] **Step 1: テストを書き換える・足す**

テスト用の組み立て（`AdStarterTests` の中）:

```swift
/// 呼ばれた順の記録と、手で発火させるタイムアウト
final class Recorder {
    var events: [String] = []
    var fireTimeout: (() -> Void)?
    var pendingConsent: ((Bool) -> Void)?
    var pendingRegulation: ((RegulatoryStatus) -> Void)?
}
```

既存の 3 件（`requestsConsentWithUnderAgeTag`・`noAdsWhenConsentDenied`・`startsAdsWhenAllowed`）を新しいシグネチャに直し、`checkRegulation` は `.notRegulated` をすぐ返す偽物にする。`startsAdsWhenAllowed` は順番で比べる（#114）:

```swift
#expect(rec.events == ["regulation", "consent", "startAds", "done:true"])
```

足すテスト:

| テスト名 | 偽物の動き | 期待 |
|---|---|---|
| `regulatedSkipsConsentAndAds` | 判定 `.regulated` | `events == ["regulation", "done:false"]` |
| `unknownRegulationStillShowsAds` | 判定 `.unknown`、UMP 許可 | `events == ["regulation", "consent", "startAds", "done:true"]` |
| `timeoutWhenConsentNeverCompletes` | UMP が完了を呼ばない → `fireTimeout()` | `events == ["regulation", "consent", "done:false"]` |
| `lateConsentAfterTimeoutIsIgnored` | 上の後で `pendingConsent?(true)` | events は変わらない（`startAds` も 2 回目の done も無い） |
| `lateRegulationAfterTimeoutSkipsConsent` | 判定が完了を呼ばない → `fireTimeout()` → `pendingRegulation?(.notRegulated)` | `events == ["regulation", "done:false"]` |
| `timeoutAfterCompletionDoesNothing` | 全部すぐ許可 → 後で `fireTimeout()` | `events == ["regulation", "consent", "startAds", "done:true"]` |
| `timeoutIsTenSeconds` | `scheduleTimeout` が受け取った秒数を記録 | `== 10` |
| `regulatedIsCheckedAgainOnNextOpen` | `AdStarter(start: makeStart(...))`。1 回目の判定 `.regulated`、2 回目 `.notRegulated` で `startIfNeeded` を 2 回 | 結果 `[false, true]`、`"regulation"` が 2 回、`"startAds"` が 1 回 |

- [ ] **Step 2:** suite 単位で走らせて落ちる（コンパイルエラー）ことを確かめる

Run: `xcodebuild test ... -only-testing:BubblePopGameTests/AdStarterTests 2>&1 | grep -E "error:|TEST (SUCCEEDED|FAILED)"`
Expected: `makeStart` の引数が合わない error

- [ ] **Step 3:** `makeStart` と `shared` を直す。冒頭のコメントの手順を「1. 規制の判定 2. UMP 3. 広告の start、10 秒で打ち切り」に直す
- [ ] **Step 4:** `BannerAdView.swift:9` を「SDK の start は最初にバナーを描くときに AdStarter が行う。読み込めたら以後は呼ばず、だめなら次に開いたとき問い合わせ直す」に直す
- [ ] **Step 5:** suite 単位で `AdStarterTests` の全件が passed（`Test case` の行で確かめる）
- [ ] **Step 6:** `git diff | cat -e` で、触っていない空行のインデントが消えていないことを確かめる
- [ ] **Step 7:** Commit

### Task 4: 全体の確認と PR

**Files:** なし（確認だけ。PR 本文）

- [ ] **Step 1:** ユニットテスト全件を流し、xcresult の集計で数える（CLAUDE.md の手順）。Expected: `passed` が 136 + 新しいテストの数、`failed 0`
- [ ] **Step 2:** Release のシミュレータビルドが通る（CLAUDE.md の Release ビルドのコマンド）。Expected: `** BUILD SUCCEEDED **`
- [ ] **Step 3:** 実機（ペアリング済みの iPhone）で、`ios-device-check` スキルに沿って Debug を入れ、設定画面を開いて `debugLog` の判定結果を読む。Expected: エラーではなく `notRegulated`（日本の普通のアカウントなので空のはず）。iOS が 26.4 未満なら `unknown` と書き、エラーかどうかは確かめられなかったと書く
- [ ] **Step 4:** PR を出す。本文に `Refs #115` `Refs #114`、Test plan、人に渡す確認（実機の機内モードで設定を開いても落ちず、通信が戻った次の起動で広告が出る／Sandbox Apple Account の Age Assurance で規制ありにしたとき広告が出ない）、マージ後に確かめること（Xcode Cloud の署名が通り、build の Archive と TestFlight が成功する）

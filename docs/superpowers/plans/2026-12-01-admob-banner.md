# #107 AdMob バナー（手順 1: コードの PR） Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 設定画面とハイスコア画面の下に、子ども向けの設定でバナー広告を出す（本番 ID は空のまま＝Release では広告なしで動く）。

**Architecture:** OtetsudaiCoin の `BannerAdView`（`UIViewRepresentable`）の形を使い、SDK の start は最初のバナーを出すときに 1 回だけ行う。広告の ID は Info.plist（ファイルを足して自動生成と合成）からビルド設定ごとに読み、空ならバナーも start もしない。

**Tech Stack:** SwiftUI / Google Mobile Ads SDK 13.x（SPM）/ Swift Testing

**Spec:** `docs/superpowers/specs/2026-12-01-admob-banner-design.md`（手順 1 だけ。AdMob 管理画面・ストアの文言・ASC の申告は別の手順）

## Global Constraints

- 置き場所は設定画面とハイスコア画面だけ。メニュー・ゲーム中・リザルト・チュートリアルには出さない
- すべてのリクエストに `ageRestrictedTreatment = .child`、`maxAdContentRating = .general`、`publisherPrivacyPersonalizationState = .disabled`、`coarseLocationCollectionEnabled = false`
- ATT・UMP・`SKAdNetworkItems`・インタースティシャル・リワードは入れない
- バナーは固定サイズ `AdSizeBanner`（320×50）
- Debug は Google のテスト用 ID。Release のアプリ ID は AdMob の本番の ID（空だと SDK 13.13 が起動時に落ちる。2026-12-01 に実測）、Release のユニット ID は空文字（本番のユニットは手順 2 の別 PR）
- ユニットテストから SDK の start と `BannerView.load` を呼ばない（CLAUDE.md の AVAudioEngine の決まりと同じ）
- `--screenshot=<画面>`（DEBUG）で起動したときはバナーを出さない
- 最小 OS は iOS 17.0。新しい `.swift` はフォルダに置けばターゲットに入る（`PBXFileSystemSynchronizedRootGroup`）

## Review Focus

1. Release（アプリ ID は本番、ユニット ID は空）で起動 → 落ちず、設定・ハイスコアを開いてもバナーの帯も隙間も出ない（Task 3 の `shouldShow` のテスト + Task 5 Step 1 の Release の UITest。アプリ ID が空の Release は起動時に落ちることを 2026-12-01 に確認済み）
2. 設定を何度も開閉しても、SDK の start は 1 回だけ（Task 2 の `startsOnlyOnce`）
3. 広告が読み込めない（オフライン）ときに、ボタンやスクロールの中身とバナーの枠が重ならない（Task 4 の手動確認・機内モード相当でスクショ）
4. iPad（13"）で、バナーが中央に 320pt で出て、レイアウトが崩れない（Task 4 のスクショ）
5. ハイスコア画面で「メニューに戻る」とバナーが隣り合わず、子どもが押し間違えにくい（バナーの上に 24pt 以上の間。Task 4 のスクショで測る）

---

### Task 1: SDK・Info.plist・ID の読み出し

**Files:**
- Modify: `app/BubblePopGame.xcodeproj/project.pbxproj`（パッケージ参照・アプリターゲットへのリンク・`INFOPLIST_FILE`・ID のビルド設定・同期フォルダの例外）
- Create: `app/BubblePopGame/Info.plist`
- Create: `app/BubblePopGame/Services/AdConfiguration.swift`
- Test: `app/BubblePopGameTests/AdConfigurationTests.swift`

**Interfaces:**
- Produces: `enum AdConfiguration { static func bannerAdUnitID(in bundle: Bundle = .main) -> String; static func applicationIdentifier(in bundle: Bundle = .main) -> String }`（キーが無いときは `""`）

- [ ] **Step 1: テスト用 ID を Google の説明で確かめる**
  Run: `curl -sL https://developers.google.com/admob/ios/test-ads` で原文を取り、アプリ ID とバナーのユニット ID を写す。
  Expected: アプリ ID `ca-app-pub-3940256099942544~1458002511`・バナー `ca-app-pub-3940256099942544/2934735716`（違っていたら原文の値を使い、この計画を直す）

- [ ] **Step 2: 失敗するテストを書く**
  `@Suite("広告の ID の読み出し (#107)")`:
  - `debugBannerUnitIsGoogleTestUnit()`: `#expect(AdConfiguration.bannerAdUnitID() == "ca-app-pub-3940256099942544/2934735716")`（テストはアプリをホストにした Debug で走るので、Debug の値が読める）
  - `debugApplicationIdentifierIsGoogleTestApp()`: `#expect(AdConfiguration.applicationIdentifier() == "ca-app-pub-3940256099942544~1458002511")`

- [ ] **Step 3: 落ちることを確かめる**
  Run: `xcodebuild test ... -only-testing:BubblePopGameTests/AdConfigurationTests`（suite 単位）
  Expected: ビルドエラー（`AdConfiguration` が無い）

- [ ] **Step 4: SDK を足す**
  pbxproj に、OtetsudaiCoin の `project.pbxproj:10,73,143,230,610-632` と同じ形で `XCRemoteSwiftPackageReference "swift-package-manager-google-mobile-ads"`（`upToNextMajorVersion`、`minimumVersion` は `git ls-remote --tags https://github.com/googleads/swift-package-manager-google-mobile-ads.git` で見た最新の 13.x）と `GoogleMobileAds` の product を、アプリターゲットにだけつなぐ。新しい ID は既存と重ならない 24 桁の 16 進にする。
  Run: `xcodebuild -resolvePackageDependencies -project app/BubblePopGame.xcodeproj`
  Expected: `Package.resolved` に `swift-package-manager-google-mobile-ads` が載る

- [ ] **Step 5: Info.plist とビルド設定を足す**
  - `Info.plist` は `GADApplicationIdentifier = $(GAD_APPLICATION_IDENTIFIER)`・`GADBannerAdUnitID = $(GAD_BANNER_AD_UNIT_ID)` の 2 キーだけ
  - アプリターゲットの Debug / Release に `INFOPLIST_FILE = BubblePopGame/Info.plist`（`GENERATE_INFOPLIST_FILE = YES` は残す）
  - `GAD_APPLICATION_IDENTIFIER`・`GAD_BANNER_AD_UNIT_ID`: Debug は Step 1 の値、Release は `""`（**後で変更**: アプリ ID が空だと起動時に落ちると Task 5 でわかり、Release のアプリ ID は本番の値にした。空にしてよいのはユニット ID だけ）
  - アプリの同期フォルダに `PBXFileSystemSynchronizedBuildFileExceptionSet`（`membershipExceptions = (Info.plist,)`）を足す（OtetsudaiCoin `project.pbxproj:36-56` と同じ形）

- [ ] **Step 6: `AdConfiguration` を書く**（`bundle.object(forInfoDictionaryKey:) as? String ?? ""`）

- [ ] **Step 7: テストが通ることと、plist にキーが入ったことを確かめる**
  Run: Step 3 と同じ → 2 件 passed。
  Run: Debug と Release（`-sdk iphonesimulator`）をビルドし、それぞれ `plutil -p <DerivedData>/.../BubblePopGame.app/Info.plist | grep GAD`
  Expected: Debug は 2 キーとも Step 1 の値、Release は 2 キーとも `""`（Task 5 の変更後は、アプリ ID が本番の値・ユニット ID が `""`）。`Info.plist` がアプリのリソースに重複コピーされた警告が出ない

- [ ] **Step 8: コミット**（`git add` はパス指定。`Package.resolved` も含める）

### Task 2: 子ども向けの設定と、1 回だけの start

**Files:**
- Modify: `app/BubblePopGame/Services/AdConfiguration.swift`
- Create: `app/BubblePopGame/Services/AdStarter.swift`
- Test: `app/BubblePopGameTests/AdConfigurationTests.swift`

**Interfaces:**
- Consumes: Task 1 の `AdConfiguration`
- Produces:
  - `protocol AdRequestConfigurationTarget: AnyObject { var ageRestrictedTreatment: AgeRestrictedTreatment { get set }; var maxAdContentRating: GADMaxAdContentRating? { get set }; var publisherPrivacyPersonalizationState: PublisherPrivacyPersonalizationState { get set } }`（プロパティの型は SDK の宣言に合わせる）。`extension RequestConfiguration: AdRequestConfigurationTarget {}`
  - `AdConfiguration.applyChildSafeSettings(to target: AdRequestConfigurationTarget)`
  - `@MainActor final class AdStarter { static let shared: AdStarter; init(start: @escaping () -> Void); private(set) var hasStarted: Bool; func startIfNeeded() }`。`shared` の `start` は「`applyChildSafeSettings(to: MobileAds.shared.requestConfiguration)` → `coarseLocationCollectionEnabled = false`（`MobileAds.shared` 側の API に合わせる）→ `MobileAds.shared.start(completionHandler: nil)`」

- [ ] **Step 1: 失敗するテストを書く**（テストは `import GoogleMobileAds` してよいが、`MobileAds.shared` には触れない）
  - `childSafeSettingsAreApplied()`: 偽の `AdRequestConfigurationTarget` に `applyChildSafeSettings` → `ageRestrictedTreatment == .child`・`maxAdContentRating == .general`・`publisherPrivacyPersonalizationState == .disabled`
  - `startsOnlyOnce()`: `var count = 0; let s = AdStarter { count += 1 }; s.startIfNeeded(); s.startIfNeeded()` → `count == 1`・`s.hasStarted`

- [ ] **Step 2: 落ちることを確かめる**（suite 単位で実行。ビルドエラーで落ちる）

- [ ] **Step 3: 実装する**（`coarseLocationCollectionEnabled` の置き場所が `RequestConfiguration` なら protocol に足し、テストにも足す）

- [ ] **Step 4: 通ることを確かめる** → 4 件 passed（Task 1 の 2 件を含む）

- [ ] **Step 5: コミット**

### Task 3: BannerAdView（出すかどうかの判定込み）

**Files:**
- Create: `app/BubblePopGame/Views/Components/BannerAdView.swift`
- Test: `app/BubblePopGameTests/BannerAdViewTests.swift`

**Interfaces:**
- Consumes: `AdConfiguration.bannerAdUnitID()`・`applicationIdentifier()`、`AdStarter.shared`
- Produces:
  - `struct BannerAdView: View`（中身は `UIViewRepresentable` の `BannerAdRepresentable`。出さないときは `EmptyView`、出すときは `.frame(width: 320, height: 50)`）
  - `static func shouldShow(adUnitID: String, applicationID: String, suppressed: Bool) -> Bool`
  - `static var isSuppressedForScreenshots: Bool`（`@MainActor`、既定 `false`）

- [ ] **Step 1: 失敗するテストを書く**（`shouldShow` だけ。View は描かない）
  - `hiddenWhenUnitIDEmpty()`: `shouldShow(adUnitID: "", applicationID: "ca-app-pub-x~1", suppressed: false) == false`
  - `hiddenWhenAppIDEmpty()`: `shouldShow(adUnitID: "ca-app-pub-x/1", applicationID: "", suppressed: false) == false`
  - `hiddenForScreenshots()`: 両方あり・`suppressed: true` → `false`
  - `shownWhenConfigured()`: 両方あり・`suppressed: false` → `true`

- [ ] **Step 2: 落ちることを確かめる**

- [ ] **Step 3: 実装する**: `BannerAdRepresentable.makeUIView` で `AdStarter.shared.startIfNeeded()` → `BannerView(adSize: AdSizeBanner)`、`adUnitID` を入れ、`rootViewController` は不要なら入れない（SDK の説明に従う）→ `load(Request())`

- [ ] **Step 4: 通ることを確かめる**（suite 単位 → 4 件 passed）。続けて:
  Run: `grep -rn -e "startIfNeeded" -e "MobileAds.shared" -e "BannerAdView()" app/BubblePopGameTests`
  Expected: `AdStarter {` の偽物の呼び出し（`startsOnlyOnce`）以外は 0 件

- [ ] **Step 5: コミット**

### Task 4: 設定・ハイスコアに置き、スクショモードで隠す

**Files:**
- Modify: `app/BubblePopGame/Views/SettingsView.swift`（`ScrollView` の後、`.navigationTitle` の前に `.safeAreaInset(edge: .bottom) { BannerAdView() }`）
- Modify: `app/BubblePopGame/Views/HighScore/HighScoreView.swift`（「メニューに戻る」ボタンの下。上に 24pt 以上の間）
- Modify: `app/BubblePopGame/ContentView.swift:143-148`（`if let shot = debugOptions.screenshot` の中で `BannerAdView.isSuppressedForScreenshots = true`）

**Interfaces:**
- Consumes: Task 3 の `BannerAdView`・`isSuppressedForScreenshots`

- [ ] **Step 1: 置く**（View 層なのでユニットテストは書かない。CLAUDE.md の「View レイヤ修正の検証戦略」に従い、下のスクショで確かめる）

- [ ] **Step 2: ユニットテスト全体を流す**
  Run: `xcodebuild test ... -only-testing:BubblePopGameTests`、件数は xcresult で数える
  Expected: 122 + 8 = 130 passed / 0 failed（main の 122 件は #108・#109 のマージ後。main が増えていればその分足す）

- [ ] **Step 3: シミュレータで見る**（iPhone 17 Pro と iPad Pro 13"、Debug。`--skip-tutorial` で起動し、使い捨ての UITest か手でスクショ）
  Expected:
  - 設定: 下に固定でテスト広告。スクロールしても重ならない
  - ハイスコア: 「メニューに戻る」の下 24pt 以上離れてテスト広告
  - メニュー・リザルト: 広告なし
  - `--screenshot=settings`: 広告なし
  - 2 周目: 設定を閉じてもう一度開いても、広告が出る（start は 1 回のまま、表示は毎回）
  - ネットワークを切った状態（Mac の Wi-Fi を切る）: 枠が空いても重ならない
  検証が終わったら `xcrun simctl terminate <SIM> com.asapapalab.BubblePopGame`（BGM が鳴り続けるため）

- [ ] **Step 4: コミット**

### Task 5: Release の確かめと PR

- [ ] **Step 1: AdMob にアプリを追加し、本番のアプリ ID を Release の `GAD_APPLICATION_IDENTIFIER` に入れる**（PO の OK 済み。Chrome で行う）。そのうえで Release をシミュレータ向けにビルドし、使い捨ての UITest で、起動 8 秒後も前面で動いている・設定とハイスコアにバナーの帯も隙間も出ないことを確かめる（Review Focus 1）
- [ ] **Step 2: `SWIFT_STRICT_CONCURRENCY=complete` でビルド**し、`AdStarter`・`BannerAdView` の周りに新しい警告が出ていないか見る（CLAUDE.md の「見えない警告」）
- [ ] **Step 3: EEA の同意の要否を読む**（設計書 6.1）。Google の EU ユーザーの同意ポリシーの説明（`curl -sL` で原文）と、AdMob の「プライバシーとメッセージ」→「欧州の規制」画面（Chrome で読むだけ）を読み、子ども向け・パーソナライズなしで UMP が要るかを PR 本文に事実と出典で書く。要るなら、UMP は別の計画にする（PO の回答: 要るなら UMP を足す）
- [ ] **Step 4: PR を出す**。本文に「Refs #107」（受け入れは配信後でないと確かめられないため `Closes` にしない）・Review Focus 5 行の確認結果・スクショ・「12-07 の計測の後でないと提出しない」を書く。マージは PO の OK の後

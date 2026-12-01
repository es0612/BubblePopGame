# #107 AdMob バナーを入れる — 設計

- 状態: 設計（2026-12-01 に PO が承認）
- 対象の版: 1.1.3（2026-11-30 の PO の判断「広告も 1.1.3 にまとめる」）
- 関連: #107（本体）、#78（ASO。12-07 頃に配信 4 週後の計測）、OtetsudaiCoin#302（子ども向けの設定）、skill `admob-monthly-review`「新しいアプリを AdMob に足すとき」

## 1. なぜやるか

PO の判断（2026-11-29）: 収益化のため、シャボン玉消しゲームに AdMob のバナーを入れる。対象は「4歳以上の全年齢」の親子向けで、子どもが画面を操作する前提なので、子ども向けの設定にする。

物差し（#107 のまま。2026-12-01 に確認ページで確定）: AdMob ホームの月の表示回数と収益。1.1.3 の配信から 1 か月で表示回数が 100 回未満なら、1.1.4 で外すか続けるかを決め直す。子ども向けの設定では収益はほぼ 0 の見込み（解釈・未確認）。

## 2. ゴール・やらないこと・失敗とみなすこと

ゴール
- 設定画面とハイスコア画面の下に、固定サイズ（320×50）のバナーを出す（2026-12-01 の PO の回答「設定とハイスコアだけ」）
- 広告のリクエストは、すべて子ども向けの扱い・内容の上限 G・パーソナライズなしにする
- ストアの文言（サブタイトル・スクショ見出し・説明文）・プライバシーポリシー・ASC の申告を、広告ありに揃える

やらないこと
- メニュー・ゲーム中・リザルト・チュートリアルには出さない
- インタースティシャル・リワード広告、ATT のダイアログ、UMP（同意フォーム）、`SKAdNetworkItems` は入れない
- 「親が買う泡のきせかえ」（大胆案）は今回検討しない（2026-12-01 の PO の回答）

失敗とみなすこと（動いても失敗）
- 子どもが通る画面（メニュー・ゲーム・リザルト・チュートリアル）に広告が出る
- パーソナライズされた広告・G を超える内容の広告がリクエストされる
- ユニットテストや CI で、本物の広告の通信や SDK の初期化が走る（#92 と同じ種類の不安定さを持ち込む）
- 「広告なし」の文言が、広告を入れた版のストアに残る。逆に、#78 の計測（12-07 頃）より前にストアのサブタイトルが変わる

## 3. 制約（事実）

- Info.plist は自動生成（`GENERATE_INFOPLIST_FILE = YES`、`project.pbxproj:402` ほか）。HiraganaMatchingGame #20 では `INFOPLIST_KEY_*` に書いたキーがビルドした plist に出なかった。`GADApplicationIdentifier` が無いと SDK は起動時に止まる（Google の説明。版ごとの挙動は未確認）
- **SDK 13.13.0 は、`GADApplicationIdentifier` が空文字だと、start を呼ばなくても起動 2.6 秒で落ちる**（2026-12-01 に Release のシミュレータで実測。`GADApplicationVerifyPublisherInitializedCorrectly` が SDK 自身のキューで例外を投げる。クラッシュログ `BubblePopGame-2026-12-01-105315.ips`）。アプリ ID だけ入れ、ユニット ID を空にした Release は、落ちず、広告も出なかった（同じ日に実測）
- 最小 OS は iOS 17.0（`IPHONEOS_DEPLOYMENT_TARGET = 17.0`）
- Google の現行の説明（https://developers.google.com/admob/ios/targeting 、2026-12-01 に curl で原文を確認）:
  - 子ども向けの扱い: `MobileAds.shared.requestConfiguration.ageRestrictedTreatment = .child`。TFCD / TFUA は非推奨
  - 内容の上限: `maxAdContentRating`（`GADMaxAdContentRatingGeneral`）
  - パーソナライズを止める: `requestConfiguration.publisherPrivacyPersonalizationState = .disabled`
  - SDK 13.12.0 からは、アプリに位置の許可があるとおおよその位置を集めるのが既定。`coarseLocationCollectionEnabled` で止められる（このアプリは位置の許可を求めていない）
- ASC の年齢カテゴリは「該当なし」で、Kids カテゴリ外（2026-11-29 に読んで確認、#107 のコメント）。Apple 5.1.4(a) の審査リスクは残る
- App Store のデベロッパー URL は `https://note.com/es0612swift` で、app-ads.txt を置けない。`https://es0612.github.io/app-ads.txt` は 2026-11-29 に公開済み（#107）
- 前例 OtetsudaiCoin: SDK 12.14.0（SPM、upToNextMajor）、`BannerAdView`（`UIViewRepresentable`・`AdSizeBanner`）、ID は Info.plist の `$(GAD_APPLICATION_IDENTIFIER)` / `$(GAD_BANNER_AD_UNIT_ID)`、起動時に `MobileAds.shared.start`。子ども向けの設定は #302 で未着手

## 4. 作り方の候補（Approaches）

| 案 | 中身 | 得るもの | 失うもの |
| --- | --- | --- | --- |
| A. OtetsudaiCoin と同じ | 起動時に `MobileAds.shared.start`、バナーは `BannerAdView` | 前例どおりで迷いがない | ユニットテストはアプリをホストにして起動するので、テストのたびに SDK の初期化と通信が走る |
| **B. 遅れて start（採用）** | A の部品を使い、最初のバナーを出すときに 1 回だけ start。ID が空ならバナーも start もしない | テストで SDK が動かない。本番 ID を作る前の Release でも壊れない | Google の推奨（起動時の初期化）から外れ、最初のバナーの表示が少し遅れる可能性（未計測） |
| C. 広告を出す画面を親だけが開ける形に変える | 保護者ゲートの後ろに設定を置く | 子どもが広告に触れない | 設定画面の使い方が変わる。今回の範囲を超える |

B は Claude の判断（2026-12-01 の確認ページの「決めておいたこと」に載せ、取り消しがなければこのまま）。

## 5. 決まっていること（作りの中身）

### 5.1 SDK と設定
- SPM で `swift-package-manager-google-mobile-ads` を追加する。版は着手時の最新の 13.x にする（`ageRestrictedTreatment` と `publisherPrivacyPersonalizationState` がビルドで通ることを確かめる。12.x で通るかは未確認）
- `AdConfiguration`（新規、`Services/`）: 
  - `static func apply(to config: RequestConfiguration)` で、`ageRestrictedTreatment = .child`、`maxAdContentRating = .general`、`publisherPrivacyPersonalizationState = .disabled`、`coarseLocationCollectionEnabled = false` を入れる
  - `static func startIfNeeded()`: 1 回だけ `apply(to: MobileAds.shared.requestConfiguration)` → `MobileAds.shared.start`。設定は start より前に入れる
  - `static var bannerAdUnitID: String`・`applicationIdentifier: String`: Info.plist から読む（空文字なら広告なし）
- `BannerAdView`（新規、`Views/Components/`）: `UIViewRepresentable`。`bannerAdUnitID` が空なら何も描かない（`EmptyView` 相当）。空でなければ `startIfNeeded()` の後に `BannerView(adSize: AdSizeBanner)` を作って `load(Request())` する。`npa=1` の extras は使わない（`publisherPrivacyPersonalizationState` に置き換える）
- Info.plist: `app/BubblePopGame/Info.plist` を足し、`INFOPLIST_FILE` に指定する（自動生成と合成される）。中身は `GADApplicationIdentifier = $(GAD_APPLICATION_IDENTIFIER)` と `GADBannerAdUnitID = $(GAD_BANNER_AD_UNIT_ID)` の 2 キー
- ビルド設定: Debug は Google のテスト用の ID（アプリ ID・バナーのユニット ID）。Release のアプリ ID は AdMob で作る本番の ID を、**コードの PR をマージする前に**入れる（空だと起動時に落ちるため。2026-12-01 の PO の回答「本番のアプリ ID を先に作る」）。Release のユニット ID は、本番の広告ユニットができるまで空文字にしておく（＝広告なしで動く）

### 5.2 画面
- 設定画面（`SettingsView`、`ScrollView` + `toolbar`）: `.safeAreaInset(edge: .bottom) { BannerAdView() }` で、スクロールしても下に固定
- ハイスコア画面（`HighScoreView`、`VStack` の中に `ScrollView` と `Spacer`）: いちばん下にバナーを置く
- どちらもバナーの高さ 50pt を取り、ボタンと重ならない（View 層なので手動とスクショで確認）
- ストアのスクショ撮影（DEBUG の `--screenshot=<画面>`、`DebugLaunchOptions.swift:29-42`）で起動したときは、バナーを出さない。設定画面はストアのスクショ 5 枚の 1 枚（`scripts/screenshots/compose_screenshots.py:34,41`）で、そのまま撮るとテスト広告が写るため（builder check の指摘。Claude の判断）

### 5.3 テスト
- `AdConfigurationTests`: `apply(to:)` の後に 4 つの値が入っていること。`bannerAdUnitID` が空のときバナーを出さない判定（`BannerAdView.shouldShow(adUnitID:)` のような純粋関数に切り出す）
- ユニットテストのどこからも `startIfNeeded()` と `BannerView.load` を呼ばない。足した後に `grep -rn "startIfNeeded\|MobileAds.shared.start" app/BubblePopGameTests` が 0 件であることを確かめる（CLAUDE.md の AVAudioEngine の決まりと同じ考え方）
- ビルドしたアプリの plist に 2 キーが入っていること: `plutil -p <App>.app/Info.plist | grep GAD`（Debug と Release の両方）
- 実機・シミュレータで、Debug ビルドの設定画面とハイスコア画面にテスト広告が出ること。メニュー・リザルトに出ないこと（スクショ）

### 5.4 プライバシーの申告
- アプリの `PrivacyInfo.xcprivacy`（集めるデータは空で宣言）は、アプリ自身が集めるものだけを書く。広告 SDK の分は SDK 同梱の manifest で申告される、という前提で、アプリ側を変えるかは Xcode の Privacy Report（アーカイブから書き出す）で確かめて決める（未確認）
- ASC の「App のプライバシー」は、Privacy Report と Google の「App Store のデータ開示」の説明を突き合わせて直す

### 5.5 外の作業（人の OK が要るもの）
| 作業 | 誰が | いつ |
| --- | --- | --- |
| AdMob に「アプリを追加」し、バナーの広告ユニットを作る | Claude（Chrome）。管理画面への書き込みなので PO の OK の後 | 実装と並行 |
| AdMob の「欧州の規制」メッセージにこのアプリを足すか | 6.1 の答えしだい | 実装と並行 |
| AdMob にオーナーの iPhone をテスト端末として登録する（TestFlight の Release ビルドで本物の広告を出して確かめるとき、自分の表示・タップが不正にならないように） | Claude（Chrome）、PO の OK の後 | 手順 2 の中 |
| デベロッパー URL（ASC）を `es0612.github.io` 配下に変える | Claude（Chrome）、PO の OK の後 | 提出前 |
| ASC の年齢制限「広告」を「はい」に、「App のプライバシー」を広告 SDK が集めるデータに合わせて直す | Claude（Chrome）、PO の OK の後。申告の中身は Google の「App Store のデータ開示」の説明を着手時に読んで決める（未確認） | 提出前 |
| サブタイトル（ja/en）・スクショ 2 枚目の見出し・説明文の「広告なし」を差し替え、スクショを作り直す | Claude（docs と `scripts/screenshots/`）→ ASC への入力は `asc-submission-prep` | **#78 の計測（12-07 頃）の後** |
| プライバシーポリシー（`docs/privacy-policy.md:22,47,79-83` と公開版）を広告ありに直す | Claude | 提出前 |
| 審査への提出 | PO | 最後 |

## 6. 順番

1. AdMob にこのアプリを追加し、本番のアプリ ID を Release に入れる。コード（5.1〜5.3）と合わせて 1 本の PR にする。Release のユニット ID は空のまま → マージしても、1.1.3 のビルドは広告なしで動く。ただし SDK はバイナリに入るので、広告 SDK 0 件を前提にした文言（`docs/app-store-metadata.md:249,335`・プライバシーポリシー）のまま提出しない。提出は手順 3 の後。12-07 より前に 1.1.3 を出す必要が出たら、そのときにこの PR を revert して出す（Claude の判断）
2. AdMob で広告ユニットを作り、Release のユニット ID を入れる PR
3. 12-07 頃に #78 の計測を取った後、ストアの文言・スクショ・プライバシーポリシー・ASC の申告を差し替える
4. TestFlight で確かめて提出

### 6.1 EEA（欧州）の同意（PO の判断待ち）
子ども向け・パーソナライズなしでも、EEA で Google 認定の同意管理（UMP）が要るかは未確認。手順 1 の中で Google の説明と AdMob の「欧州の規制」画面を読んで確かめる。**要るとわかったら UMP を足す**（2026-12-01 の PO の回答。配信地域は今のまま）。LeafTimer に UMP の前例がある（`LeafTimer/app/LeafTimer/Components/AdsConsentServices.swift`、`-UMPDebugGeographyEEA` で検証）。

## 7. 作る人に任せること

- `BannerAdView` の細かい作り（`UIViewRepresentable` のまま / SwiftUI のラッパー）
- 広告が読み込めなかったときに 50pt の枠を残すか詰めるか（どちらでもよい。ボタンと重ならないこと）
- テスト用 ID の値（Google の説明から写す）
- 同期フォルダ（`PBXFileSystemSynchronizedRootGroup`）に置いた `Info.plist` がリソースとしてコピーされないようにする扱い
- UI テスト（`-testPlan Full`）で広告を止める方法

## 8. 未確認のこと

- `ageRestrictedTreatment` などが使える SDK の最小の版
- 子ども向け・パーソナライズなしで EEA に配信するときに UMP が要るか（OtetsudaiCoin#302 でも未確認）
- 広告 SDK を入れたときの「App のプライバシー」の申告の中身
- 遅れて start したときの、最初のバナーが出るまでの時間

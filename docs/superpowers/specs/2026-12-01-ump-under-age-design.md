# #107 UMP（EEA の同意管理）を足す — 短い設計

- 状態: 設計（2026-12-01 に PO がチャットで承認「おけ」）
- 関連: #107、`docs/superpowers/specs/2026-12-01-admob-banner-design.md` §6.1

## なぜやるか
Google は、EEA・英国・スイスで広告を配信するパブリッシャーに、認定 CMP の利用を求めている（https://support.google.com/admob/answer/13554116 、2026-12-01 に原文を確認）。PO の回答（2026-12-01「要るなら UMP を足す」）に従い、Google の UMP SDK を使う。

## 決まっていること
- **全員を「同意年齢未満」としてタグ付けし、同意画面を出さない**（2026-12-01 の PO の回答）。子ども向けの設定（child・G 上限）と揃える。Google は、子ども向けアプリは UMP のこのタグで GDPR の画面を出さないようにする、と説明している（同ページ）

## 確かめた事実（2026-12-01、シミュレータで EEA のふりをして実行）
| | タグあり | タグなし |
| --- | --- | --- |
| エラー | なし | なし |
| 同意の状態 | Obtained | Required |
| 同意画面 | Unavailable | Available |
| `canRequestAds` | true | false |
| 「同意を変える」入口 | NotRequired | Required |

→ タグありなら同意画面は出ず、広告を読み込め、設定に「同意を変える」ボタンは要らない。

**訂正（2026-12-01、最終レビューの後）**: 上の表は Google のサンプルのアプリ ID で取った結果だった。**本番のアプリ ID では、AdMob に「欧州の規制」のメッセージが無いと、UMP は日本でも EEA でも `Code=4`（no form(s) configured for the input app ID）を返した**。PO の OK を取り、AdMob に「BubblePopGame GDPR message」（英語・プライバシーポリシー https://es0612.github.io/BubblePopGame/ ・「同意しない」ボタンあり）を作って公開した。公開の直後に本番 ID で取り直した結果:

| 本番 ID・タグあり | EEA | 日本 |
| --- | --- | --- |
| エラー | なし | なし |
| 同意の状態 | Obtained | NotRequired |
| 同意画面 | Unavailable | Unavailable |
| `canRequestAds` | true | true |
| 「同意を変える」入口 | NotRequired | NotRequired |

## 作り方（Approaches）
- **採用: `AdStarter` の中で、広告の start の前に UMP を呼ぶ**。最初にバナーを出すときに 1 回だけ、`RequestParameters.isTaggedForUnderAgeOfConsent = true` で `requestConsentInfoUpdate` → 終わったら `canRequestAds` が true のときだけ、子ども向けの設定を入れて `MobileAds.shared.start` → バナーを読み込む
- 不採用: 起動時に呼ぶ（Google の例の形）。ユニットテストのたびに UMP の通信が走る（#92 と同じ種類の不安定さ）
- 不採用: LeafTimer のように同意画面を出す。PO の回答と、子ども向けの設定に合わない

## 変わるところ
- `AdStarter`: start を非同期にする。`startIfNeeded(completion: (Bool) -> Void)`（`Bool` は広告を読み込んでよいか）。2 回目以降は、1 回目の結果を待ってから同じ結果を返す
- `BannerAdRepresentable`: completion が true のときだけ `load(Request())`
- テスト: 偽物の UMP（`isTaggedForUnderAgeOfConsent` が true で呼ばれたか・`canRequestAds` が false なら広告の start を呼ばないか・2 回呼んでも UMP の問い合わせは 1 回か）。本物の UMP はテストから呼ばない
- 問い合わせがエラーのとき: 広告を出さない（`canRequestAds` が false のまま）。そのとき、次に画面を開いたら問い合わせ直すかは、作る人に任せる

## やらないこと
- 同意画面・「同意を変える」ボタン・ATT

## 確かめ方
- ユニットテスト（上の 3 件）と、使い捨ての UITest で `-UMPDebugGeographyEEA` 相当のデバッグ設定を入れて、同意画面が出ずにテスト広告が出ること

## 未確認
- 実機（日本）と EEA の実機での振る舞い（シミュレータのデバッグ設定でしか確かめていない）

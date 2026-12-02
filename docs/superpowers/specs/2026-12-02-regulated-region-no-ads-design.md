# 規制地域では広告を start しない（#115）＋ UMP の後回し 3 件（#114）設計

- 日付: 2026-12-02
- 関連: #115（テキサス州法 SB 2420 の「重大な変更」）、#114（PR #111 の後回し）、#107（AdMob）
- ステータス: in-progress（PO が 2026-12-02 の確認ページ 3 回目で承認）

## 何のためか

1.1.3 で初めて広告が入る。テキサス州などの規制がある地域では、広告を入れることが
「重大な変更」にあたり、未成年には保護者の承認が要る可能性がある（#115。法的な範囲は PO の判断で、未確認）。
子ども向けのアプリなので、**子どもに何も聞かず**、規制がある人には広告を出さないことで、承認の流れそのものを要らなくする。

## 決まったこと（PO、2026-12-02 の確認ページ 2 回目）

| 問い | 答え |
|---|---|
| 作り方 | 規制地域では広告を start しない。誰にもダイアログを出さない（r2-q1 = 安い案） |
| 規制を判定できないとき（iOS 26.4 未満・判定がエラー） | 今までどおり広告を出す（r2-q2 = 暫定。26.4 未満の端末の割合は未確認） |

1 回目（r1-q1）の (a)「広告だけを保護者の同意の後に出す」は、「同意を取らずに出さない」に読み替える。

## 比べた作り方

| 案 | 中身 | 採否 |
|---|---|---|
| 見本どおり | Apple の見本「Implementing age assurance and permissions」の流れ。`requestAgeRange` のダイアログ → 未成年は `PermissionButton` で保護者に承認を送る → iCloud KVS に記録 | 不採用。子どもにシステムのダイアログが 2 種出る。手間 L |
| **安い案** | `AgeRangeService.shared.requiredRegulatoryFeatures` が空でなければ、広告を start しない | **採用**。手間 S。規制地域の大人の分の広告も出ない |
| 対応しない | 根拠だけ残す | 1 回目で不採用 |

## 動き

`AdStarter.makeStart` の順番を次のように変える（今は 2 から始まる）。

1. **規制の判定**: iOS 26.4 以上なら `requiredRegulatoryFeatures` を読む
   - 空でない → 広告を start せず `done(false)`。UMP にも問い合わせない
   - 空 → 2 へ
   - 26.4 未満・エラー（`notAvailable` など）→ 判定できないとして 2 へ（PO の r2-q2）
2. UMP に同意年齢未満のタグを付けて問い合わせる（今までどおり）
3. 読み込めるなら、子ども向けの設定を入れて広告を start → `done(true)`

規制ありで `done(false)` のときは、`AdStarter` は `.idle` に戻る。次にバナーを開いたときにもう一度判定する
（地域や設定が変わったときに追いつける。判定は端末の中の問い合わせで、通信の量は未確認）。

### 判定の決め方（テストできる純粋な関数）

```swift
/// features が nil = 判定できない（26.4 未満・エラー）
static func shouldBlockAds(regulatoryFeatures: Set<AgeRangeService.RegulatoryFeature>?) -> Bool
```

- `nil` → false（出す）
- 空 → false
- 1 つでもある → true（どの種類かは見ない。見本の `isComplianceRequired = !isEmpty` と同じ）

型が 26.4 にしかないので、実際は `@available` の外で扱える形（例: 「規制あり／なし／不明」の enum）に写してから渡す。形は計画で決める。

## #114 の 3 件

| 件 | やること |
|---|---|
| オフラインで UMP の完了が来ない | `makeStart` に**タイムアウト**を足す。決まった秒数のうちに完了が来なければ `done(false)` にし、後から来た完了は無視する。偽の UMP（完了を呼ばない）でテストする。秒数は計画で決める |
| `startsAdsWhenAllowed` が順番を見ていない | 呼ばれた順を配列に記録し、「規制の判定 → UMP → 広告の start → 完了」を比べる |
| `BannerAdView.swift:9` のコメント | 「1 回だけ」を「読み込めたら以後は呼ばない。だめなら次に開いたとき問い合わせ直す」に直す |

タイムアウトは、実機の機内モードで UMP の完了が来るかを測る前に足す。完了が来ても来なくても、足して壊れることはない
（来るなら先に完了が届き、タイムアウトは何もしない）。実機の機内モードの確認は、人に渡す確認表に残す。

## テスト

- `shouldBlockAds`: nil／空／1 つ以上 の 3 件
- `makeStart`: 規制あり → UMP も広告の start も 0 回・結果 false／規制なし → 今までどおり／判定できない → 今までどおり
- 順番: 記録した配列で比べる（#114）
- タイムアウト: 完了を呼ばない偽の UMP で、結果 false が 1 回だけ返る。その後に完了が来ても、2 回目は返らない
- 本物の `requiredRegulatoryFeatures` はユニットテストから呼ばない（偽物を渡す）

## 未確認（計画の最初に確かめる）

- `requiredRegulatoryFeatures` に entitlement（`com.apple.developer.declared-age-range`）が要るか。見本は capability を足している。
  要るなら App ID に capability を足す必要があり、Apple の開発者アカウントへの書き込みになるので PO の OK を取る。
  Xcode Cloud の自動署名で通るかも未確認 → PR は `Refs #115` にし、マージ後のビルドで確かめるまで validating
- 規制ありの値は、実機と Sandbox Apple Account（Settings > Developer > Sandbox Apple Account > Manage > Age Assurance）でしか出ない。
  シミュレータで呼ぶ試しは、アプリの起動が拒否されて測れなかった（2026-12-02）
- この作り方で法的に足りるか（PO の判断。必要なら専門家）

## 作らないもの

- 年齢を聞くダイアログ、保護者への承認、iCloud KVS への記録
- 「規制地域なので広告を出していません」のような表示
- 判定結果の保存（毎回判定し直す）

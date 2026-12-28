# RELEASE v1.1.5 — 連続ボーナスと画面の表示の直し

- 対象: BubblePopGame v1.1.5 の App Store 提出
- 作成: 2026-12-28
- 状態: 申請準備中（審査への提出は PO の OK を取ってから）

## バージョン

| キー | 値 | 根拠 |
| --- | --- | --- |
| `MARKETING_VERSION` | **1.1.5** | ストアで配信中の最新は 1.1.4（2026-12-28 に iTunes Lookup で jp / us とも確認。タグ `v1.1.4` = `50d44df` / build 74）。main は #153 で 1.1.5 に上げ済み |

## このバージョンの内容

| 項目 | 内容 | PR |
| --- | --- | --- |
| 連続ボーナス | チャレンジ（通常）で、5 個目からの連続に 1 個につき +1 点。これまでは常に 0 点だった（#69 の 1 項目） | #157 |
| 設定の文字切れ | 設定の項目名が iPhone で「…」と切れない（#151） | #159 |
| チュートリアルの白い帯 | 背景を画面の上下の端まで広げた（#156） | #159 |
| ゲーム画面の白い帯 | 背景を画面の上下の端まで広げた。タッチを受ける範囲は変えていない（#158） | #160 |

## ビルド

| build | ビルド元 | Xcode Cloud | TestFlight |
| --- | --- | --- | --- |
| 75 | `dbe68c1`（#153） | COMPLETE/SUCCEEDED（automation-loop の asc/status.md） | 内部テスト |
| 76 | `bbebbf0`（#157） | Test・Archive 成功 | 内部テスト |
| 77 | `2c3fc7a`（#159） | Test・Archive 成功 | 内部テスト |
| **78** | `8c7de24`（#160） | Test・Archive 成功（commit の check-runs） | 内部テスト（2026-12-28 08:51 JST の TestFlight の通知メール）。**1.1.5 に紐付ける** |

## 提出前チェックリスト

### コード側
- [x] ユニットテスト 200 件成功・失敗 0（#160、CI・Mac とも）
- [x] Release の Archive が通る（Xcode Cloud の Archive - iOS の成功で代える）

### 手動確認（TestFlight の実機で）
- [x] 連続ボーナス: PO が build 76 で確認（2026-12-27）
- [x] ゲーム画面の上下の端: PO が build 78 で確認（2026-12-28）
- [x] 最新 OS での起動: iOS 27.2 の iPhone 17・iPad Pro 11 インチのシミュレータ（#160 の確認。手元のビルドで、build 78 そのものではない）と、PO の実機の build 78

### App Store Connect 側（`asc-submission-prep`）
- [ ] 1.1.5 の版を作り、What's New（ja / en）を入れて読み戻す
- [ ] build 78 を紐付けて読み戻す
- [ ] 引き継がれた値を読む: プロモーション用テキスト・説明文・キーワード・スクショの枚数
- [ ] 年齢制限の未回答 0・プライバシーのエラーなし
- [ ] 審査への提出（PO の OK の後）

### 提出後（審査を通ったら）
- [ ] iTunes Lookup で 1.1.5 の配信を確かめる
- [ ] `8c7de24` に `v1.1.5` の注釈付きタグを push する
- [ ] 同じ日に `MARKETING_VERSION` を 1.1.6 に上げる PR（`release-version-bump-check`）

## What's New

ja:
```
チャレンジ（通常）で泡を続けて割ると、5個目からボーナスの点が入るようになりました（これまでは点が増えていませんでした）。そのほか、ゲームとチュートリアルの画面の上下に白い帯が出る問題と、設定の文字が途中で切れる問題を直しました。
```

en:
```
Pop bubbles in a row in Challenge (Normal) and you now earn bonus points from the 5th bubble on (the bonus was not being added before). Also fixed white bands at the top and bottom of the game and tutorial screens, and text being cut off in Settings.
```

絵文字は入れない（ASC が ja / en とも「無効な文字」で拒否する）。

## 変えないもの

- 説明文・キーワード・プロモーション用テキスト: 1.1.4 の文のまま。1.1.5 の変更で事実と違う文になる箇所はない
- スクショ: 1.1.4 の 4 枚のまま。ゲーム画面の上に、今回直した白い帯が細く写っているが、遊び方や画面の部品は同じなので撮り直さない（Claude の判断。次に撮り直すときに直る）

## 1.1.5 に入れないもの

- #87（泡の専用の音）・#69 の残りの項目・#143・#146
- 広告が出ている状態の設定画面と、最大の文字サイズ（AX5）での項目名の折り返しは未確認・未対応（#159 の「残り」）

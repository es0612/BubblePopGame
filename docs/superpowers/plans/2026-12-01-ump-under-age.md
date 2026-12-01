# #107 UMP（同意年齢未満のタグ） Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 最初のバナーを出すときに、UMP に「同意年齢未満」のタグを付けて問い合わせ、広告を読み込んでよいときだけ広告の start とバナーの読み込みを行う。

**Architecture:** `AdStarter` の start を非同期（完了で `Bool`）にし、UMP の問い合わせ → 子ども向け設定 → `MobileAds.shared.start` の順を、差し替えられる 2 つの関数（問い合わせ・広告の start）で組み立てる。テストは偽物で組み立てだけを確かめる。

**Tech Stack:** SwiftUI / Google Mobile Ads SDK 13.13 / UserMessagingPlatform（GoogleMobileAds パッケージに含まれる）/ Swift Testing

**Spec:** `docs/superpowers/specs/2026-12-01-ump-under-age-design.md`

## Global Constraints
- 全員に `RequestParameters.isTaggedForUnderAgeOfConsent = true`。同意画面（`ConsentForm`）・「同意を変える」入口・ATT は作らない
- 本物の UMP（`ConsentInformation.shared`）と `MobileAds.shared` はテストから呼ばない
- 問い合わせがエラー、または `canRequestAds` が false なら、その回は広告を start せず、バナーも読み込まない

## Review Focus
1. 設定を開いてすぐ閉じる（問い合わせが終わる前に View が消える）→ 落ちない・二重に読み込まない（Task 1 `waitersAllGetSameResult` + Task 2 の手動確認）
2. 問い合わせが失敗した後、次に画面を開いたら問い合わせ直す（Task 1 `retriesAfterFailure`）
3. 設定とハイスコアを続けて開く → 問い合わせは 1 回（Task 1 `requestsConsentOnce`）
4. オフラインで起動 → 広告なしで普通に動く（Task 2 の手動確認: 問い合わせのエラー → 広告なし）
5. EEA（デバッグ設定）で、同意画面が出ずにテスト広告が出る（Task 2 の使い捨て UITest）

---

### Task 1: AdStarter を非同期にし、UMP を組み込む

**Files:**
- Modify: `app/BubblePopGame/Services/AdStarter.swift`
- Modify: `app/BubblePopGameTests/AdConfigurationTests.swift`（`startsOnlyOnce` を新しい形に置き換え）

**Interfaces:**
- Produces:
  - `typealias AdStarter.Start = (@escaping (Bool) -> Void) -> Void`
  - `init(start: @escaping Start)`、`func startIfNeeded(completion: @escaping (Bool) -> Void)`（実行中に来た呼び出しは、1 回目の結果を待って同じ値を受け取る。結果が `false` なら次の呼び出しで問い合わせ直す）
  - `static func makeStart(requestConsent: @escaping (_ underAge: Bool, _ done: @escaping (Bool) -> Void) -> Void, startAds: @escaping () -> Void) -> Start`（`requestConsent` を `underAge: true` で呼び、`true` なら `startAds()` の後に `done(true)`、`false` なら `done(false)`）
  - `shared` は `makeStart` に本物（`ConsentInformation.shared.requestConsentInfoUpdate` → `canRequestAds`、エラーは false／子ども向け設定 → `MobileAds.shared.start`）を渡す

- [ ] **Step 1: 失敗するテストを書く**（`@MainActor`、すべて偽物）
  - `requestsConsentWithUnderAgeTag()`: `makeStart` の `requestConsent` が `underAge == true` で 1 回呼ばれる
  - `noAdsWhenConsentDenied()`: `requestConsent` が `false` → `startAds` は 0 回、completion は `false`
  - `startsAdsWhenAllowed()`: `true` → `startAds` 1 回、completion は `true`
  - `requestsConsentOnce()`: `AdStarter` に 2 回 `startIfNeeded` → start は 1 回、2 つの completion とも `true`
  - `waitersAllGetSameResult()`: start の完了を保留したまま 2 回呼び、後で完了 → 2 つとも同じ値
  - `retriesAfterFailure()`: 1 回目 `false` → 2 回目の `startIfNeeded` で start が再び呼ばれる
- [ ] **Step 2: 落ちることを確かめる**（suite 単位）
- [ ] **Step 3: 実装する**（`import UserMessagingPlatform` がアプリで通らなければ、pbxproj にパッケージの `UserMessagingPlatform` product を足す）
- [ ] **Step 4: 通ることを確かめる**。続けて `grep -rn -e "ConsentInformation" -e "MobileAds.shared" app/BubblePopGameTests` → 0 件
- [ ] **Step 5: コミット**

### Task 2: バナーを completion で読み込み、確かめる

**Files:**
- Modify: `app/BubblePopGame/Views/Components/BannerAdView.swift`（`makeUIView` で `startIfNeeded { ok in if ok { banner.load(Request()) } }`。`banner` は weak に捕まえる）

- [ ] **Step 1: UnitTest 全体**（xcresult で数える。131 − 1 + 6 = 136 passed / 0 failed）
- [ ] **Step 2: 使い捨ての worktree の UITest**（iPhone 17 Pro、Debug）: ① 普通に設定・ハイスコアにテスト広告が出る ② `-UMPProbeEEA` の代わりに、worktree だけで `DebugSettings.geography = .EEA` を入れたビルドで、同意画面が出ずにテスト広告が出る ③ 設定を開いてすぐ閉じても落ちない
- [ ] **Step 3: Release（本番アプリ ID・ユニット ID 空）で起動して落ちないこと**（使い捨て UITest、前回と同じ手順）
- [ ] **Step 4: コミット → PR（Refs #107）**。マージは PO の OK の後

# プライバシーポリシー / Privacy Policy

**最終更新日 / Last Updated**: 2026年12月2日 / December 2, 2026（1.1.3 で広告を入れたため改定 / revised for ads in 1.1.3）

> 📢 **公開版（App Store Connect に登録する URL）**: https://es0612.github.io/BubblePopGame/
> （`gh-pages` ブランチの `index.html` で配信。この md は repo 内ソース。内容を変えたら HTML も更新すること。1.1.3 で広告を入れたため、md を先に改定した。HTML は当初 1.1.3 の提出に合わせて更新する予定だったが、2026-12-06 に PO が「今日公開」を選び、同日 08:20 に公開した。#107）

---

## 日本語版

### プライバシーポリシー

当アプリ「シャボン玉消しゲーム」（以下「本アプリ」）は、ユーザーのプライバシーを最重要視し、個人情報の保護に関して細心の注意を払っています。本プライバシーポリシーは、本アプリにおけるユーザー情報の取り扱いについて説明するものです。

#### 1. 情報の収集

**本アプリ（開発者）は、ユーザーの個人情報を収集いたしません。**

ただし、広告を表示するため、広告 SDK（Google Mobile Ads SDK）が端末の情報を Google に送ります（「7. 広告・課金」を参照）。

開発者が収集しない情報：
- 氏名、住所、電話番号、メールアドレス等の個人識別情報
- 広告ID（IDFA）：取得の許可を求めません（App Tracking Transparency のダイアログを表示しません）
- 正確な位置情報
- 連絡先情報
- 写真や動画
- その他一切の個人情報

#### 2. データの保存

本アプリで生成・保存されるデータは以下のとおりです：

**ローカル保存データ（デバイス内のみ）**
- ゲームスコア記録
- ゲーム設定（音量、BGM選択、振動設定等）
- ゲーム統計情報（プレイ回数、最高スコア等）

これらのデータは全て：
- ユーザーのデバイス内にのみ保存
- 外部サーバーへの送信はなし（広告の表示は「7. 広告・課金」を参照）
- Apple標準のSwiftDataフレームワークを使用
- iOSのサンドボックス内で安全に管理

#### 3. データの共有

**ゲームの記録や設定を第三者と共有することはありません。**

- 広告ネットワーク：Google AdMob を使って広告を表示します（「7. 広告・課金」を参照）
- 分析ツールとの連携なし
- SNS連携機能なし
- クラウド同期機能なし

#### 4. データの削除

ユーザーは以下の方法でデータを削除できます：

- **設定リセット**: アプリ内設定画面から「設定をリセット」を実行
- **アプリ削除**: デバイスからアプリを削除することで全データが削除

データ削除後の復旧は不可能です。重要なスコア記録がある場合はご注意ください。

#### 5. アクセシビリティ機能

本アプリはアクセシビリティ向上のため、以下のiOS標準機能を使用します：

- VoiceOver（画面読み上げ機能）
- Dynamic Type（文字サイズ調整）

これらの機能使用時も、個人情報の収集や外部送信は一切行いません。

#### 6. 音響・触覚フィードバック

本アプリの音響・触覚フィードバック機能：

- **BGM・効果音**: アプリ内蔵音源のみ使用
- **振動フィードバック**: iOS標準のUIImpactFeedbackGeneratorを使用
- **マイクアクセス**: 不使用
- **音声録音**: 不使用

#### 7. 広告・課金

**広告**

本アプリは Google AdMob（Google Mobile Ads SDK）を使い、設定画面とハイスコア画面の下にバナー広告を表示します。ゲームで遊んでいる画面には広告を表示しません。

- 子ども向けの扱い（child-directed treatment）で広告を依頼し、パーソナライズ広告（行動履歴や興味関心に基づく広告）は配信されません
- 広告の内容は、すべての年齢向け（General Audiences）に限定しています
- 広告ID（IDFA）の取得の許可は求めません（App Tracking Transparency のダイアログを表示しません）
- 広告の配信に必要な端末の情報（端末の種類、OS のバージョン、ネットワークの状態、IP アドレス、おおよその位置など）が、広告 SDK を通じて Google のサーバーに送られます。これは Google Mobile Ads SDK の標準的な動作です
- 欧州などで同意の確認が必要な地域向けに、Google User Messaging Platform を組み込んでいます。利用者を「同意年齢未満」として扱うため、同意の画面は表示しません
- 法令で年齢に応じた対応が求められる地域（iOS が報告する地域）では、広告を表示しません

Google による広告配信時のデータの取り扱いは、Google のプライバシーポリシー（https://policies.google.com/privacy ）をご覧ください。

**課金**

本アプリには以下の要素は含まれません：

- アプリ内購入機能
- 有料コンテンツ
- サブスクリプション機能

#### 8. 児童のプライバシー

本アプリは4歳以上の全年齢を対象としており、開発者は13歳未満の児童からも個人情報を収集いたしません。広告は子ども向けの扱い（パーソナライズなし・すべての年齢向けの内容）で配信し、ゲームで遊んでいる画面には表示しません。

#### 9. セキュリティ

データセキュリティについて：

- 全データはデバイス内のみで処理
- iOS標準のサンドボックス内で隔離
- ネットワーク通信は広告の表示のときだけ（ゲームの記録や設定は送りません）
- 暗号化はiOSの標準機能に依存

#### 10. プライバシーポリシーの変更

本プライバシーポリシーを変更する場合は：

- アプリアップデート時に新しいポリシーを明示
- 重要な変更がある場合は事前通知
- 常に最新版をアプリ内で確認可能

#### 11. お問い合わせ

プライバシーに関するご質問やご懸念がございましたら、App Store のアプリページからお問い合わせください。

#### 12. 適用法令

本プライバシーポリシーは、日本国の個人情報保護法および関連法令に準拠しています。

---

## English Version

### Privacy Policy

This privacy policy applies to the "Bubble Pop Game" app (hereinafter referred to as "the App") and explains how we handle user information. We prioritize user privacy and take utmost care in protecting personal information.

#### 1. Information Collection

**The App (the developer) does not collect personal information from users.**

However, to show ads, the ad SDK (Google Mobile Ads SDK) sends device information to Google (see "7. Advertising & Purchases").

Information the developer does NOT collect:
- Personal identification information (name, address, phone number, email address, etc.)
- Advertising identifier (IDFA): the App does not ask for permission (no App Tracking Transparency prompt)
- Precise location
- Contact information
- Photos or videos
- Any other personal information

#### 2. Data Storage

The App generates and stores the following data:

**Local Storage Data (Device Only)**
- Game score records
- Game settings (volume, BGM selection, vibration settings, etc.)
- Game statistics (play count, high scores, etc.)

All this data is:
- Stored only on the user's device
- Never transmitted to external servers (for ads, see "7. Advertising & Purchases")
- Managed using Apple's standard SwiftData framework
- Securely handled within iOS sandbox

#### 3. Data Sharing

**The App does not share your game records or settings with third parties.**

- Advertising network: the App uses Google AdMob to show ads (see "7. Advertising & Purchases")
- No analytics tool integration
- No social media integration features
- No cloud synchronization features

#### 4. Data Deletion

Users can delete data through the following methods:

- **Settings Reset**: Execute "Reset Settings" from the in-app settings screen
- **App Deletion**: Delete the app from the device to remove all data

Data recovery after deletion is impossible. Please be cautious if you have important score records.

#### 5. Accessibility Features

The App uses the following iOS standard features to improve accessibility:

- VoiceOver (screen reading function)
- Dynamic Type (text size adjustment)

Even when using these features, no personal information is collected or transmitted externally.

#### 6. Audio & Haptic Feedback

The App's audio and haptic feedback features:

- **BGM & Sound Effects**: Uses only built-in app audio sources
- **Vibration Feedback**: Uses iOS standard UIImpactFeedbackGenerator
- **Microphone Access**: Not used
- **Audio Recording**: Not used

#### 7. Advertising & Purchases

**Advertising**

The App uses Google AdMob (Google Mobile Ads SDK) to show a banner ad at the bottom of the Settings and High Scores screens. No ads are shown while you play.

- Ads are requested with child-directed treatment, so personalized ads (based on behavior or interests) are not served
- Ad content is limited to General Audiences
- The App does not ask for permission to use the advertising identifier (IDFA) and shows no App Tracking Transparency prompt
- Device information needed to serve ads (device type, OS version, network status, IP address, approximate location, etc.) is sent to Google's servers through the ad SDK. This is the standard behavior of the Google Mobile Ads SDK
- For regions that require consent (such as Europe), the App includes Google User Messaging Platform. Users are treated as under the age of consent, so no consent form is shown
- In regions where the law requires age-based measures (as reported by iOS), the App shows no ads

For how Google handles data when serving ads, see Google's Privacy Policy (https://policies.google.com/privacy ).

**Purchases**

The App does not include:

- In-app purchase functionality
- Paid content
- Subscription functionality

#### 8. Children's Privacy

The App is designed for ages 4+, and the developer does not collect personal information from children under 13. Ads are served with child-directed treatment (no personalized ads, General Audiences content only) and are never shown while playing.

#### 9. Security

Regarding data security:

- All data is processed only on the device
- Isolated within iOS standard sandbox
- Network communication only to show ads (game records and settings are never sent)
- Encryption relies on iOS standard functionality

#### 10. Privacy Policy Changes

When changing this privacy policy:

- New policy will be clearly indicated during app updates
- Prior notification for significant changes
- Latest version always available within the app

#### 11. Contact

For questions or concerns regarding privacy, please contact us through the App Store app page.

#### 12. Applicable Laws

This privacy policy complies with Japan's Personal Information Protection Act and related laws, as well as international privacy standards.

---

## 言語について / Language Note

このプライバシーポリシーは日本語版が正本であり、英語版は便宜上の翻訳です。両者に齟齬がある場合は、日本語版が優先されます。

This privacy policy is originally written in Japanese, and the English version is provided for convenience. In case of any discrepancy between the two versions, the Japanese version shall prevail.

---

**アプリ名 / App Name**: シャボン玉消しゲーム / Bubble Pop Game  
**開発者 / Developer**: [Developer Name]  
**連絡先 / Contact**: App Store アプリページ / App Store App Page

*本プライバシーポリシーは、アプリの機能変更や法令改正に伴い、予告なく変更される場合があります。*

*This privacy policy may be changed without notice due to app functionality changes or legal amendments.*
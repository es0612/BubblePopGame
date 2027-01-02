<h1><a href="https://apps.apple.com/jp/app/id6748926018"><!-- 絵:hero --><picture><source media="(min-width: 481px)" srcset="docs/readme/hide.svg" width="0" height="0"><source media="(prefers-color-scheme: dark)" srcset="docs/readme/hero-narrow-dark.svg"><img src="docs/readme/hero-narrow-light.svg" width="100%" align="absbottom" alt=""></picture><picture><source media="(max-width: 480px), (min-width: 668px) and (max-width: 767px), (min-width: 932px)" srcset="docs/readme/hide.svg" width="0" height="0"><source media="(prefers-color-scheme: dark)" srcset="docs/readme/hero-compact-dark.svg"><img src="docs/readme/hero-compact-light.svg" width="100%" align="absbottom" alt=""></picture><picture><source media="(max-width: 667px), (min-width: 768px) and (max-width: 931px), (min-width: 1266px)" srcset="docs/readme/hide.svg" width="0" height="0"><source media="(prefers-color-scheme: dark)" srcset="docs/readme/hero-mid-dark.svg"><img src="docs/readme/hero-mid-light.svg" width="100%" align="absbottom" alt=""></picture><picture><source media="(max-width: 1265px)" srcset="docs/readme/hide.svg" width="0" height="0"><source media="(prefers-color-scheme: dark)" srcset="docs/readme/hero-dark.svg"><img src="docs/readme/hero-light.svg" align="absbottom" alt="シャボン玉消しゲーム / Bubble Pop。虹色のシャボン玉がただよい、順に割れる"></picture><!-- /絵 --></a></h1>

**シャボン玉消しゲーム / Bubble Pop**: 虹色のシャボン玉を指先で割る、iPhone・iPad のゲームです。時間なしの「のんびり」から、スコアを競うチャレンジまで、3 つの遊び方があります。

A soothing casual game for iPhone and iPad where you pop rainbow-colored soap bubbles with your fingertips.

<p><a href="https://apps.apple.com/jp/app/id6748926018"><!-- 絵:store --><picture><source media="(prefers-color-scheme: dark)" srcset="docs/readme/store-dark.svg"><img src="docs/readme/store-light.svg" align="absbottom" alt="App Store でシャボン玉消しゲームを見る / View Bubble Pop on the App Store"></picture><!-- /絵 --></a></p>

App Store: [シャボン玉消しゲーム](https://apps.apple.com/jp/app/id6748926018)（無料。iPhone と iPad、iOS 17 以上。広告は設定とハイスコアの画面だけで、遊んでいる間は出ません）

Free, iOS 17 or later. Ads appear only on the Settings and High Scores screens, never during play.

[3 つの遊び方](#modes) ／ [だれでも遊べるように](#care) ／ [開発メモ](#dev)

<h2><a id="modes"></a><!-- 絵:h-modes --><picture><source media="(prefers-color-scheme: dark)" srcset="docs/readme/h-modes-dark.svg"><img src="docs/readme/h-modes-light.svg" align="absbottom" alt="3 つの遊び方"></picture><!-- /絵 --></h2>

<p><!-- 絵:modes --><picture><source media="(min-width: 481px)" srcset="docs/readme/hide.svg" width="0" height="0"><source media="(prefers-color-scheme: dark)" srcset="docs/readme/modes-narrow-dark.svg"><img src="docs/readme/modes-narrow-light.svg" width="100%" align="absbottom" alt=""></picture><picture><source media="(max-width: 480px), (min-width: 668px) and (max-width: 767px), (min-width: 932px)" srcset="docs/readme/hide.svg" width="0" height="0"><source media="(prefers-color-scheme: dark)" srcset="docs/readme/modes-compact-dark.svg"><img src="docs/readme/modes-compact-light.svg" width="100%" align="absbottom" alt=""></picture><picture><source media="(max-width: 667px), (min-width: 768px) and (max-width: 931px), (min-width: 1266px)" srcset="docs/readme/hide.svg" width="0" height="0"><source media="(prefers-color-scheme: dark)" srcset="docs/readme/modes-mid-dark.svg"><img src="docs/readme/modes-mid-light.svg" width="100%" align="absbottom" alt=""></picture><picture><source media="(max-width: 1265px)" srcset="docs/readme/hide.svg" width="0" height="0"><source media="(prefers-color-scheme: dark)" srcset="docs/readme/modes-dark.svg"><img src="docs/readme/modes-light.svg" align="absbottom" alt="1. のんびり: 時間なし。割った数だけが増えていく。2. チャレンジ: 30〜180 秒で、割ってスコアを競う。3. 数字順: 1 から順番に割る。正しい順なら 2 倍"></picture><!-- /絵 --></p>

- **のんびり / Relax**: 時間で終わらず、点も記録も残りません。小さな子も自分のペースで遊べます / No time limit, no score, no records
- **チャレンジ / Challenge**: 30〜180 秒の中で、割ってスコアを競います / Pop against the clock
- **数字順 / Numbered**: 1 から順番に割ります。正しい順なら点が 2 倍、まちがえると時間が減ります / Pop the numbers in order

<h2><a id="care"></a><!-- 絵:h-care --><picture><source media="(prefers-color-scheme: dark)" srcset="docs/readme/h-care-dark.svg"><img src="docs/readme/h-care-light.svg" align="absbottom" alt="だれでも遊べるように"></picture><!-- /絵 --></h2>

- **VoiceOver**: 音声の案内で遊べます。くわしくは[アクセシビリティガイド](docs/accessibility-guide.md) / Play with audio guidance
- **文字の大きさと色 / Text size and color**: 文字サイズの設定に合わせて変わり、色の見え方の違いにも配慮しています / Supports Dynamic Type, with color vision in mind
- **音と手ざわり / Sound and haptics**: BGM は 3 曲。割れる音と振動は、設定で止められます / 3 BGM tracks, sound effects and vibration can be turned off
- **プライバシー / Privacy**: スコアや設定は端末の中だけに保存します。広告を出すために、広告の仕組み（Google AdMob）が端末の情報を Google に送ります。くわしくは[プライバシーポリシー](docs/privacy-policy.md) / Scores and settings stay on your device. Google AdMob receives device information to show ads

<h2><a id="dev"></a>開発メモ / Development</h2>

SwiftUI、SwiftData、AVAudioEngine、Swift Testing で作っています（MVVM）。

```bash
git clone https://github.com/es0612/BubblePopGame.git
cd BubblePopGame
open app/BubblePopGame.xcodeproj
```

- 開発の説明（構成、テスト、リリース、ゲームの決まり、書き方の約束）/ Development notes: [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md)
- ストアの文 / Store metadata: [docs/app-store-metadata.md](docs/app-store-metadata.md)
- サポート / Support: [docs/support-documentation.md](docs/support-documentation.md)、[Issues](https://github.com/es0612/BubblePopGame/issues)
- 利用規約 / Terms: [docs/terms-of-service.md](docs/terms-of-service.md)

### この README の絵

絵は `docs/readme/gen/gen.mjs` が作ります。SVG は手で直さず、文や数字は `gen.mjs` の `DATA` を直して流します（`docs/readme/` の SVG と、この README の絵のタグが入れ替わります）。

```bash
npm i --no-save opentype.js @expo-google-fonts/zen-maru-gothic && node docs/readme/gen/gen.mjs
```

### ライセンス / License

MIT（[LICENSE](LICENSE)）

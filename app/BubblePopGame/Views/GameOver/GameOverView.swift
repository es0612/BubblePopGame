//
//  GameOverView.swift
//  BubblePopGame
//
//  Created on 2025/08/04
//

import SwiftUI

struct GameOverView: View {
    let viewModel: GameViewModel
    @State private var showingStats = false
    @State private var buttonsEnabled = false   // #36: GO直後の流れ弾タップ防止
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// アクセシビリティの文字サイズか（#144: メニューと同じく、絵を文字の上に置き、行数の上限を外す）
    private var isAX: Bool { dynamicTypeSize.isAccessibilitySize }

    /// ボタンの中身（絵と文字）の並べ方。大きい文字では縦に並べる
    private var buttonLabelLayout: AnyLayout {
        isAX ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout())
    }

    /// ボタンの文字。標準では 2 行まで・縮めて収め、大きい文字では全文を出す
    private func buttonText(_ key: String, comment: String) -> some View {
        Text(NSLocalizedString(key, comment: comment))
            .lineLimit(isAX ? nil : 2)
            .minimumScaleFactor(isAX ? 1.0 : 0.7)
            .multilineTextAlignment(.center)
    }

    /// ゲームオーバー表示直後、この秒数だけボタンを無効化する
    private let buttonActivationDelay: TimeInterval = 0.7
    
    /// 「もう一度プレイ」: 直前と同じ遊び方で始める（チャレンジ・のんびり共通）
    private var playAgainButton: some View {
        Button(action: {
            viewModel.audioService.playSFX(name: "button_tap")
            viewModel.startGame()
        }) {
            buttonLabelLayout {
                Image(systemName: "arrow.clockwise")
                buttonText("gameover_play_again", comment: "Play again button")
            }
            .font(.title2)
            .fontWeight(.semibold)
            .foregroundColor(.white)
            .padding()
            .frame(maxWidth: .infinity)
            .background(Color.green)
            .cornerRadius(10)
        }
        .accessibilityIdentifier("gameOverPlayAgain")
    }

    /// 「メニューに戻る」（チャレンジ・のんびり共通）
    private var backToMenuButton: some View {
        Button(action: {
            viewModel.audioService.playSFX(name: "button_tap")
            viewModel.gameState = .menu
        }) {
            buttonLabelLayout {
                Image(systemName: "house")
                buttonText("menu_back_to_menu", comment: "Back to menu button")
            }
            .font(.title2)
            .fontWeight(.semibold)
            .foregroundColor(.blue)
            .padding()
            .frame(maxWidth: .infinity)
            .background(Color.blue.opacity(0.1))
            .cornerRadius(10)
        }
        .accessibilityIdentifier("gameOverBackToMenu")
    }

    var body: some View {
        if viewModel.isRelaxMode {
            relaxBody
        } else {
            challengeBody
        }
    }

    private var challengeBody: some View {
        scrollable {
        VStack(spacing: 30) {
            // ゲーム終了タイトル
            VStack(spacing: 10) {
                Text(NSLocalizedString("gameover_title", comment: "Game over title"))
                    .font(.largeTitle)
                    .fontWeight(.bold)
                    .foregroundColor(.orange.accessible())
                
                Text(NSLocalizedString("gameover_congratulations", comment: "Congratulations message"))
                    .font(.headline)
                    .foregroundColor(.secondary)
            }
            
            // スコア表示セクション
            VStack(spacing: 20) {
                ScoreCard(title: NSLocalizedString("gameover_final_score", comment: "Final score title"), value: "\(viewModel.score)", color: .orange.accessible())
                
                (isAX ? AnyLayout(VStackLayout(spacing: 15)) : AnyLayout(HStackLayout(spacing: 15))) {
                    ScoreCard(title: NSLocalizedString("gameover_bubbles_count", comment: "Bubbles count title"), value: "\(viewModel.bubblesPopped)", color: .blue.accessible())
                    ScoreCard(title: NSLocalizedString("gameover_max_chain", comment: "Max chain title"), value: "\(viewModel.bestStreak)", color: .purple.accessible())
                }
                
                ScoreCard(title: NSLocalizedString("gameover_accuracy", comment: "Accuracy title"), value: String(format: NSLocalizedString("percentage_format", comment: "Percentage format"), viewModel.calculateAccuracy() * 100), color: .green.accessible())
            }
            
            // ボタン群
            VStack(spacing: 15) {
                playAgainButton
                
                backToMenuButton
                
                Button(action: {
                    showingStats.toggle()
                    viewModel.audioService.playSFX(name: "button_tap")
                }) {
                    buttonLabelLayout {
                        Image(systemName: "chart.bar")
                        buttonText("gameover_detailed_stats", comment: "Detailed stats button")
                    }
                    .font(.title3)
                    .fontWeight(.semibold)
                    .foregroundColor(.purple)
                    .padding()
                    .frame(maxWidth: .infinity)
                    .background(Color.purple.opacity(0.1))
                    .cornerRadius(10)
                }
            }
            .modifier(guardedButtonGroup)

            if showingStats {
                VStack(spacing: 10) {
                    Text(NSLocalizedString("gameover_stats_title", comment: "Game statistics title"))
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    VStack(spacing: 8) {
                        StatRow(label: NSLocalizedString("gameover_play_time", comment: "Play time label"), value: String(format: NSLocalizedString("seconds_format", comment: "Seconds format"), viewModel.elapsedPlaySeconds))
                    }
                }
                .padding()
                .background(Color.gray.opacity(0.1))
                .cornerRadius(10)
                .padding(.horizontal, 30)
            }
            
            Spacer()
        }
        .padding()
        }
        .background(gameOverBackground)
        .onAppear(perform: disableButtonsBriefly)
    }

    /// のんびり: 「おしまい！」と割った数だけ（スコア・正確率・詳細統計は出さない）
    private var relaxBody: some View {
        scrollable {
        VStack(spacing: 30) {
            VStack(spacing: 10) {
                Text(NSLocalizedString("gameover_title", comment: "Game over title"))
                    .font(.largeTitle)
                    .fontWeight(.bold)
                    .foregroundColor(.orange.accessible())

                Text(String(format: NSLocalizedString("gameover_relax_popped_format", comment: "Relax result: number of bubbles popped"), viewModel.bubblesPopped))
                    .font(.title)
                    .fontWeight(.bold)
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("relaxResultCount")
            }

            VStack(spacing: 15) {
                playAgainButton
                backToMenuButton
            }
            .modifier(guardedButtonGroup)

            Spacer()
        }
        .padding()
        }
        .background(gameOverBackground)
        .onAppear(perform: disableButtonsBriefly)
    }

    /// 入りきらない分はスクロールで見せる（#144）。入るときは弾まず、標準の見た目は変えない
    private func scrollable<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        let body = content()
        return GeometryReader { geometry in
            ScrollView {
                body
                    .frame(maxWidth: .infinity, minHeight: geometry.size.height, alignment: .top)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    /// ボタン群の見た目と、押せない時間の効き方（チャレンジ・のんびり共通）
    private var guardedButtonGroup: GuardedButtonGroup {
        GuardedButtonGroup(isEnabled: buttonsEnabled)
    }

    private var gameOverBackground: some View {
        LinearGradient(colors: [.blue.accessible().opacity(0.22), .green.accessible().opacity(0.10)],
                      startPoint: .top, endPoint: .bottom)
    }

    private func disableButtonsBriefly() {
        buttonsEnabled = false
        DispatchQueue.main.asyncAfter(deadline: .now() + buttonActivationDelay) {
            buttonsEnabled = true
        }
    }
}

/// ボタン群の余白・無効化・半透明・アニメーション（#36: GO 直後の流れ弾タップ防止）
private struct GuardedButtonGroup: ViewModifier {
    let isEnabled: Bool

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 30)
            .disabled(!isEnabled)
            .opacity(isEnabled ? 1.0 : 0.35)
            .animation(.easeIn(duration: 0.3), value: isEnabled)
    }
}

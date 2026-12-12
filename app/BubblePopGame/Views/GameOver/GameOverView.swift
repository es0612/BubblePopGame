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

    /// ゲームオーバー表示直後、この秒数だけボタンを無効化する
    private let buttonActivationDelay: TimeInterval = 0.7
    
    /// 「もう一度プレイ」: 直前と同じ遊び方で始める（チャレンジ・のんびり共通）
    private var playAgainButton: some View {
        Button(action: {
            viewModel.audioService.playSFX(name: "button_tap")
            viewModel.startGame()
        }) {
            HStack {
                Image(systemName: "arrow.clockwise")
                Text(NSLocalizedString("gameover_play_again", comment: "Play again button"))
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
            HStack {
                Image(systemName: "house")
                Text(NSLocalizedString("menu_back_to_menu", comment: "Back to menu button"))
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
                
                HStack(spacing: 15) {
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
                    HStack {
                        Image(systemName: "chart.bar")
                        Text(NSLocalizedString("gameover_detailed_stats", comment: "Detailed stats button"))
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
            .padding(.horizontal, 30)
            .disabled(!buttonsEnabled)
            .opacity(buttonsEnabled ? 1.0 : 0.35)
            .animation(.easeIn(duration: 0.3), value: buttonsEnabled)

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
        .background(
            LinearGradient(colors: [.blue.accessible().opacity(0.22), .green.accessible().opacity(0.10)],
                          startPoint: .top, endPoint: .bottom)
        )
        .onAppear {
            buttonsEnabled = false
            DispatchQueue.main.asyncAfter(deadline: .now() + buttonActivationDelay) {
                buttonsEnabled = true
            }
        }
    }

    /// のんびり: 「おしまい！」と割った数だけ（スコア・正確率・詳細統計は出さない）
    private var relaxBody: some View {
        VStack(spacing: 30) {
            VStack(spacing: 10) {
                Text(NSLocalizedString("gameover_title", comment: "Game over title"))
                    .font(.largeTitle)
                    .fontWeight(.bold)
                    .foregroundColor(.orange.accessible())

                Text(String(format: NSLocalizedString("gameover_relax_popped_format", comment: "Relax result: number of bubbles popped"), viewModel.bubblesPopped))
                    .font(.title)
                    .fontWeight(.bold)
                    .accessibilityIdentifier("relaxResultCount")
            }

            VStack(spacing: 15) {
                playAgainButton
                backToMenuButton
            }
            .padding(.horizontal, 30)
            .disabled(!buttonsEnabled)
            .opacity(buttonsEnabled ? 1.0 : 0.35)
            .animation(.easeIn(duration: 0.3), value: buttonsEnabled)

            Spacer()
        }
        .padding()
        .background(gameOverBackground)
        .onAppear(perform: disableButtonsBriefly)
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
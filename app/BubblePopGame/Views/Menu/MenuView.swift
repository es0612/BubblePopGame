//
//  MenuView.swift
//  BubblePopGame
//
//  Created on 2025/08/04
//

import SwiftUI

struct MenuView: View {
    let gameViewModel: GameViewModel
    @Environment(\.colorScheme) private var colorScheme
    
    var body: some View {
        GeometryReader { geometry in
            let isIPad = geometry.size.width > 600
            let spacing: CGFloat = isIPad ? 60 : 40
            
            VStack(spacing: spacing) {
            Text(NSLocalizedString("game_title", comment: "Game title"))
                .font(.largeTitle)
                .fontWeight(.bold)
                .foregroundColor(Color.blue.accessible())
                .accessibilityLabel(NSLocalizedString("accessibility_game_title", comment: "Game title accessibility"))
                .accessibilityHint(NSLocalizedString("accessibility_game_title_hint", comment: "Game title hint"))
            
            VStack(spacing: 20) {
                // のんびり（主役）: 絵と大きさで選べるよう、いちばん大きく塗りつぶす
                Button(action: {
                    gameViewModel.startRelaxGame()
                    gameViewModel.audioService.playSFX(name: "button_tap")
                }) {
                    HStack(spacing: 12) {
                        Image(systemName: "bubbles.and.sparkles.fill")
                        Text(NSLocalizedString("menu_relax_start", comment: "Relax start button"))
                            .minimumScaleFactor(0.7)
                            .lineLimit(2)
                    }
                    .font(.title)
                    .fontWeight(.bold)
                    .foregroundColor(.white)
                    .padding(.vertical, 32)
                    .padding(.horizontal)
                    .frame(maxWidth: .infinity)
                    .background(Color.blue.accessible())
                    .cornerRadius(16)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityIdentifier("mainMenuRelaxStart")
                .accessibilityLabel(NSLocalizedString("menu_relax_start", comment: "Relax start accessibility"))
                .accessibilityHint(NSLocalizedString("accessibility_relax_start_hint", comment: "Relax start hint"))
                .accessibilityAddTraits(.isButton)
                
                // チャレンジ: 枠だけにして、のんびりより控えめにする
                let challengeTitle = String(
                    format: NSLocalizedString("menu_challenge_start_format", comment: "Challenge start button"),
                    gameViewModel.challengeSeconds
                )
                Button(action: {
                    gameViewModel.startChallengeGame()
                    gameViewModel.audioService.playSFX(name: "button_tap")
                }) {
                    HStack(spacing: 8) {
                        Image(systemName: "timer")
                        Text(challengeTitle)
                            .minimumScaleFactor(0.7)
                            .lineLimit(2)
                    }
                    .font(.title3)
                    .fontWeight(.semibold)
                    .foregroundColor(Color.blue.accessible())
                    .padding(.vertical, 16)
                    .padding(.horizontal)
                    .frame(maxWidth: .infinity)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.blue.accessible(), lineWidth: 2)
                    )
                }
                .accessibilityElement(children: .ignore)
                .accessibilityIdentifier("mainMenuGameStart")
                .accessibilityLabel(challengeTitle)
                .accessibilityHint(NSLocalizedString("accessibility_start_game_hint", comment: "Start game hint"))
                .accessibilityAddTraits(.isButton)
                
                // 設定・ハイスコアは横並びの小さいボタン
                HStack(spacing: 12) {
                    Button(action: {
                        gameViewModel.gameState = .settings
                        gameViewModel.audioService.playSFX(name: "button_tap")
                    }) {
                        Text(NSLocalizedString("menu_settings", comment: "Settings button"))
                            .minimumScaleFactor(0.7)
                            .lineLimit(2)
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundColor(Color.blue.accessible())
                            .padding()
                            .frame(maxWidth: .infinity)
                            .background(Color.blue.accessible().opacity(0.1))
                            .cornerRadius(10)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityIdentifier("mainMenuSettings")
                    .accessibilityLabel(NSLocalizedString("accessibility_settings", comment: "Settings accessibility"))
                    .accessibilityHint(NSLocalizedString("accessibility_settings_hint", comment: "Settings hint"))
                    .accessibilityAddTraits(.isButton)
                    
                    // ハイスコア表示ボタン
                    Button(action: {
                        gameViewModel.gameState = .highScore
                        gameViewModel.audioService.playSFX(name: "button_tap")
                    }) {
                        Text(NSLocalizedString("menu_high_score", comment: "High score button"))
                            .minimumScaleFactor(0.7)
                            .lineLimit(2)
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundColor(Color.purple.accessible())
                            .padding()
                            .frame(maxWidth: .infinity)
                            .background(Color.purple.accessible().opacity(0.1))
                            .cornerRadius(10)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityIdentifier("mainMenuHighScore")
                    .accessibilityLabel(NSLocalizedString("accessibility_high_score", comment: "High score accessibility"))
                    .accessibilityHint(NSLocalizedString("accessibility_high_score_hint", comment: "High score hint"))
                    .accessibilityAddTraits(.isButton)
                }
            }
            .padding(.horizontal, 40)
            
            Spacer()
            }
            .padding(isIPad ? 60 : 20)
            .background(
                LinearGradient(colors: [.cyan.opacity(0.3), .blue.opacity(0.1)], 
                              startPoint: .top, endPoint: .bottom)
            )
        }
    }
}
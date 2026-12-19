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
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    
    var body: some View {
        GeometryReader { geometry in
            let isIPad = geometry.size.width > 600
            let spacing: CGFloat = isIPad ? 60 : 40
            // アクセシビリティの文字サイズでは、絵を文字の上に置き、行数の上限を外して全文を見せる
            let isAX = dynamicTypeSize.isAccessibilitySize
            let iconLayout = isAX ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 12))
            let challengeLayout = isAX ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
            let smallLayout = isAX ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
            let lineLimit: Int? = isAX ? nil : 2
            let scale: CGFloat = isAX ? 1.0 : 0.7
            
            ScrollView {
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
                        iconLayout {
                            Image(systemName: "bubbles.and.sparkles.fill")
                            Text(NSLocalizedString("menu_relax_start", comment: "Relax start button"))
                                .minimumScaleFactor(scale)
                                .lineLimit(lineLimit)
                                .multilineTextAlignment(.center)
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
                        challengeLayout {
                            Image(systemName: "timer")
                            Text(challengeTitle)
                                .minimumScaleFactor(scale)
                                .lineLimit(lineLimit)
                                .multilineTextAlignment(.center)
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
                    smallLayout {
                        Button(action: {
                            gameViewModel.gameState = .settings
                            gameViewModel.audioService.playSFX(name: "button_tap")
                        }) {
                            Text(NSLocalizedString("menu_settings", comment: "Settings button"))
                                .minimumScaleFactor(scale)
                                .lineLimit(lineLimit)
                                .multilineTextAlignment(.center)
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .foregroundColor(Color.blue.accessible())
                                .padding()
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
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
                                .minimumScaleFactor(scale)
                                .lineLimit(lineLimit)
                                .multilineTextAlignment(.center)
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .foregroundColor(Color.purple.accessible())
                                .padding()
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .background(Color.purple.accessible().opacity(0.1))
                                .cornerRadius(10)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityIdentifier("mainMenuHighScore")
                        .accessibilityLabel(NSLocalizedString("accessibility_high_score", comment: "High score accessibility"))
                        .accessibilityHint(NSLocalizedString("accessibility_high_score_hint", comment: "High score hint"))
                        .accessibilityAddTraits(.isButton)
                    }
                    // 片方だけ 2 行になっても、2 つのボタンの高さをそろえる（#144）
                    .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 40)
            
                Spacer()
                }
                .padding(isIPad ? 60 : 20)
                .frame(minHeight: geometry.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
            .background(
                LinearGradient(colors: [.cyan.opacity(0.3), .blue.opacity(0.1)], 
                              startPoint: .top, endPoint: .bottom)
            )
        }
    }
}
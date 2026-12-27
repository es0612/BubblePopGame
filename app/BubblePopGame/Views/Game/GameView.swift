//
//  GameView.swift
//  BubblePopGame
//
//  Created on 2025/08/04
//

import SwiftUI

struct GameView: View {
    let viewModel: GameViewModel
    @State private var particleEffectViewModel = ParticleEffectViewModel()
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Background（背景だけを画面の端まで広げる。#158）
                // 遊ぶ場所の層に入れて広げると、時計の横やホームバーに触れたタッチまで空振りに数え、
                // 連鎖が切れる。別の層に分け、タッチも受けない
                LinearGradient(colors: [.blue.opacity(0.3), .cyan.opacity(0.1)], 
                              startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                
                // 遊ぶ場所（泡・パーティクル）。泡を割るタッチはこの層だけで受ける（#137）
                ZStack {
                    // 泡のない所のタッチも受ける透明な面。広さはセーフエリアの中だけ
                    Color.clear
                        .contentShape(Rectangle())
                    
                    // Bubbles
                    ForEach(viewModel.bubbles) { bubble in
                        BubbleView(bubble: bubble)
                    }
                    .animation(.spring(response: 0.5, dampingFraction: 0.8), value: viewModel.bubbles.count)
                    
                    // Particle Effects
                    ParticleEffectView(viewModel: particleEffectViewModel)
                }
                .onTouchDown { location in
                    // 指を離したときでなく、置いた瞬間に割る（#94）
                    viewModel.handleBubbleTap(at: location)
                }
                
                // HUD（遊ぶ場所の上の兄弟の層）
                VStack {
                    // HUD の帯はタッチを受け止め、下の遊ぶ場所に通さない。
                    // ポーズボタンを押したとき、ポーズより先に「泡をたたいた」扱いになるのを防ぐ（#137）
                    VStack {
                        if viewModel.isRelaxMode {
                            relaxHUD
                        } else {
                            challengeHUD
                        }
                    }
                    .contentShape(Rectangle())
                    
                    Spacer()
                    
                    // ポーズ状態のオーバーレイ
                    if viewModel.gameState == .paused {
                        PauseOverlayView(gameViewModel: viewModel)
                    }
                }
            }
            .onAppear {
                viewModel.updateScreenBounds(geometry.frame(in: .local))
                viewModel.setupParticleEffectViewModel(particleEffectViewModel)
                if viewModel.gameState != .playing {
                    viewModel.startGame()
                }
            }
            .onChange(of: geometry.size) { _, newSize in
                viewModel.updateScreenBounds(CGRect(origin: .zero, size: newSize))
            }
        }
    }

    // チャレンジ中の HUD（スコア・連鎖・レベル・残り時間・プログレスバー）
    @ViewBuilder
    private var challengeHUD: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(NSLocalizedString("game_score", comment: "Score label"))
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.8))
                Text("\(viewModel.score)")
                    .font(.title)
                    .fontWeight(.bold)
                    .foregroundColor(.white)
                if viewModel.currentStreak >= 3 {
                    Text(String(format: NSLocalizedString("game_chain", comment: "Chain label"), viewModel.currentStreak))
                        .font(.caption2)
                        .foregroundColor(.yellow)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(NSLocalizedString("accessibility_current_score", comment: "Current score accessibility").replacingOccurrences(of: "%d", with: "\(viewModel.score)") + (viewModel.currentStreak >= 3 ? String(format: NSLocalizedString("accessibility_chain_info", comment: "Chain info accessibility"), viewModel.currentStreak) : ""))
            
            Spacer()
            
            VStack(alignment: .center, spacing: 2) {
                if viewModel.isNumberedMode {
                    // レベル表示
                    HStack(spacing: 4) {
                        Text(String(format: NSLocalizedString("game_level", comment: "Level label"), viewModel.currentLevel))
                            .font(.caption2)
                            .fontWeight(.bold)
                            .foregroundColor(.orange)
                        if viewModel.perfectChain > 0 {
                            Text(String(format: NSLocalizedString("chain_multiplier_format", comment: "Perfect chain multiplier format"), viewModel.perfectChainBonusMultiplier))
                                .font(.caption2)
                                .foregroundColor(.green)
                        }
                    }
                    
                    Text(NSLocalizedString("game_next_number", comment: "Next number label"))
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.8))
                    Text("\(viewModel.nextExpectedNumber)")
                        .font(.largeTitle)
                        .fontWeight(.bold)
                        .foregroundColor(.yellow)
                    
                    // スピードボーナス表示
                    if viewModel.speedBonus > 1.0 {
                        Text(String(format: NSLocalizedString("multiplier_format", comment: "Speed bonus multiplier"), viewModel.speedBonus))
                            .font(.caption2)
                            .foregroundColor(.cyan)
                    }
                } else {
                    Text(NSLocalizedString("game_bubbles_popped", comment: "Bubbles popped label"))
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.8))
                    Text("\(viewModel.bubblesPopped)")
                        .font(.headline)
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(viewModel.isNumberedMode ? String(format: NSLocalizedString("accessibility_next_number", comment: "Next number accessibility"), viewModel.nextExpectedNumber) : String(format: NSLocalizedString("accessibility_bubbles_popped", comment: "Bubbles popped accessibility"), viewModel.bubblesPopped))
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 4) {
                Text(NSLocalizedString("game_time_remaining", comment: "Time remaining label"))
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.8))
                Text(String(format: NSLocalizedString("seconds_format", comment: "Seconds format"), Int(viewModel.timeRemaining)))
                    .font(.title)
                    .fontWeight(.bold)
                    .foregroundColor(viewModel.timeRemaining <= 10 ? .red : .white)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(String(format: NSLocalizedString("accessibility_time_remaining", comment: "Time remaining accessibility"), Int(viewModel.timeRemaining)) + (viewModel.timeRemaining <= 10 ? NSLocalizedString("accessibility_time_warning", comment: "Time warning accessibility") : ""))
            
            pauseButton
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 15)
                .fill(Color.black.opacity(0.4))
                .shadow(radius: 5)
        )
        .padding(.horizontal)
        
        // プログレスバー（時間）
        ProgressView(value: viewModel.timeRemaining, total: viewModel.gameSettings.gameTime)
            .progressViewStyle(LinearProgressViewStyle())
            .scaleEffect(x: 1, y: 2, anchor: .center)
            .accentColor(viewModel.timeRemaining <= 10 ? .red : .cyan)
            .padding(.horizontal)
    }

    // のんびり中の HUD: 割った数とポーズボタンだけ（急かすものは出さない）
    private var relaxHUD: some View {
        HStack {
            HStack(spacing: 8) {
                Image(systemName: "bubbles.and.sparkles.fill")
                    .font(.title2)
                    .foregroundColor(.white)
                Text("\(viewModel.bubblesPopped)")
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(.white)
                    .monospacedDigit()
                    // 数は折り返さず、桁が増えたら縮めて 1 行に収める（#144）
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(String(format: NSLocalizedString("accessibility_bubbles_popped", comment: "Bubbles popped accessibility"), viewModel.bubblesPopped))
            .accessibilityIdentifier("relaxPoppedCount")

            Spacer()

            pauseButton
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 15)
                .fill(Color.black.opacity(0.4))
                .shadow(radius: 5)
        )
        .padding(.horizontal)
    }

    // ポーズボタン（チャレンジ・のんびりで共通）
    @ViewBuilder
    private var pauseButton: some View {
        if viewModel.gameState == .playing {
            Button(action: {
                viewModel.pauseGame()
            }) {
                Image(systemName: "pause.circle.fill")
                    .font(.title2)
                    .foregroundColor(.white)
                    .padding(8)
                    .background(Color.black.opacity(0.5))
                    .clipShape(Circle())
            }
            .accessibilityLabel(NSLocalizedString("accessibility_pause", comment: "Pause accessibility"))
            .accessibilityHint(NSLocalizedString("accessibility_pause_hint", comment: "Pause hint accessibility"))
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("gamePauseButton")
        }
    }
}
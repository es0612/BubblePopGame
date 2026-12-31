//
//  SoundEffectPlayer.swift
//  BubblePopGame
//
//  #87: 通知音・キーボード音の代用をやめ、専用の効果音（Sfx/*.wav）を鳴らす。
//  音は scripts/sounds/make_sfx.py で作る
//

import AVFoundation

/// 効果音の種類。rawValue は AudioService.playSFX(name:) に渡す名前
enum SoundEffect: String, CaseIterable {
    case bubblePop = "bubble_pop"
    case buttonTap = "button_tap"
    case gameOver = "game_over"
    case wrongNumber = "error_sound"
    case levelUp = "level_up"

    /// 音源のファイル名（拡張子なし）。割れる音は高さちがいの 4 つ
    var resourceNames: [String] {
        switch self {
        case .bubblePop: return (1...4).map { "sfx_pop_\($0)" }
        case .buttonTap: return ["sfx_button"]
        case .gameOver: return ["sfx_finish"]
        case .wrongNumber: return ["sfx_wrong"]
        case .levelUp: return ["sfx_level_up"]
        }
    }

    /// 同じファイルを重ねて鳴らせる数。続けて押しても前の音を途中で切らないため
    var overlapCount: Int {
        switch self {
        case .bubblePop, .buttonTap, .wrongNumber: return 3
        case .gameOver, .levelUp: return 1
        }
    }

    var resourceURLs: [URL] {
        resourceNames.compactMap { Bundle.main.url(forResource: $0, withExtension: "wav") }
    }

    /// 次に鳴らすファイルの番号。同じ高さの音が続くと機械的に聞こえるので、直前と同じものは選ばない
    static func nextVariant<G: RandomNumberGenerator>(after last: Int?, count: Int, using generator: inout G) -> Int {
        guard count > 1 else { return 0 }
        guard let last, (0..<count).contains(last) else { return Int.random(in: 0..<count, using: &generator) }
        let next = Int.random(in: 0..<(count - 1), using: &generator)
        return next >= last ? next + 1 : next
    }
}

/// 効果音を鳴らす。作っただけでは何も読み込まず、オーディオサーバーにも触れない（#92）。
/// 読み込みと再生は専用のキューで行い、連打しても画面の描画を止めない。中の状態はすべてこのキューの上だけで触る
final class SoundEffectPlayer {
    private final class Voice {
        let players: [AVAudioPlayer]
        private var next = 0

        init(url: URL, overlapCount: Int) throws {
            players = try (0..<overlapCount).map { _ in try AVAudioPlayer(contentsOf: url) }
        }

        func play(volume: Float) {
            let player = players[next]
            next = (next + 1) % players.count
            player.volume = volume
            player.currentTime = 0
            player.play()
        }
    }

    private let queue = DispatchQueue(label: "BubblePopGame.SoundEffectPlayer", qos: .userInteractive)
    private var voices: [SoundEffect: [Voice]]?
    private var lastVariant: [SoundEffect: Int] = [:]

    func play(_ effect: SoundEffect, volume: Float) {
        queue.async { [self] in
            guard let candidates = loadedVoices()[effect], !candidates.isEmpty else { return }
            var generator = SystemRandomNumberGenerator()
            let index = SoundEffect.nextVariant(after: lastVariant[effect], count: candidates.count, using: &generator)
            lastVariant[effect] = index
            candidates[index].play(volume: volume)
        }
    }

    /// 最初の 1 回で全部の音を読み込む（合わせて約 250KB）
    private func loadedVoices() -> [SoundEffect: [Voice]] {
        if let voices { return voices }
        var loaded: [SoundEffect: [Voice]] = [:]
        for effect in SoundEffect.allCases {
            loaded[effect] = effect.resourceURLs.compactMap { url -> Voice? in
                do {
                    return try Voice(url: url, overlapCount: effect.overlapCount)
                } catch {
                    debugLog("❌ Failed to load SFX \(url.lastPathComponent): \(error)")
                    return nil
                }
            }
        }
        voices = loaded
        return loaded
    }
}

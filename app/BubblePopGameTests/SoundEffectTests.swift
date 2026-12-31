//
//  SoundEffectTests.swift
//  BubblePopGameTests
//
//  #87: 専用の効果音。音源が入っていて読み込めること・音量が効くこと・鳴らす順番
//  （音は鳴らさない。CI でオーディオサーバーに触れないため。#92）
//

import Testing
import AVFoundation
@testable import BubblePopGame

@MainActor
@Suite("専用の効果音 (#87)")
struct SoundEffectTests {

    @Test("画面から呼んでいる名前は、すべて効果音に対応している",
          arguments: ["bubble_pop", "button_tap", "game_over", "error_sound", "level_up"])
    func everyUsedNameHasSound(name: String) {
        #expect(SoundEffect(rawValue: name) != nil)
    }

    @Test("音源がアプリに入っていて、読み込めて、短い", arguments: SoundEffect.allCases)
    func resourcesAreBundledAndReadable(effect: SoundEffect) throws {
        let urls = effect.resourceURLs
        #expect(urls.count == effect.resourceNames.count)

        // 終わりの音は余韻つきで 1.4 秒。それ以外は遊びのじゃまをしないよう 0.8 秒まで
        let limit = effect == .gameOver ? 1.5 : 0.8
        for url in urls {
            let player = try AVAudioPlayer(contentsOf: url)
            #expect(player.duration > 0.03, "\(url.lastPathComponent)")
            #expect(player.duration < limit, "\(url.lastPathComponent)")
        }
    }

    @Test("割れる音は、直前と同じ高さを続けて選ばず、4 つとも使う")
    func popVariantsDoNotRepeat() {
        var generator = SystemRandomNumberGenerator()
        let count = SoundEffect.bubblePop.resourceNames.count
        var last: Int?
        var used: Set<Int> = []
        for _ in 0..<500 {
            let next = SoundEffect.nextVariant(after: last, count: count, using: &generator)
            #expect((0..<count).contains(next))
            #expect(next != last)
            used.insert(next)
            last = next
        }
        #expect(used.count == count)
    }

    @Test("音源が 1 つの効果音は、続けて鳴らせる")
    func singleVariantAlwaysPlays() {
        var generator = SystemRandomNumberGenerator()
        #expect(SoundEffect.nextVariant(after: 0, count: 1, using: &generator) == 0)
    }

    @Test("効果音音量のスライダーの値が、鳴らす音量になる")
    func sliderChangesActualVolume() {
        let service = AudioServiceImpl()
        service.setSFXVolume(0.3)
        #expect(service.effectiveSFXVolume == 0.3)
        service.setSFXVolume(1.0)
        #expect(service.effectiveSFXVolume == 1.0)

        service.setSFXEnabled(false)
        #expect(service.effectiveSFXVolume == 0)
    }

    @Test("BGM を使わないときは、ほかのアプリの音楽を止めない種類にする")
    func sessionCategoryDependsOnBGM() {
        #expect(AudioServiceImpl.sessionCategory(usesBGM: false) == .ambient)
        #expect(AudioServiceImpl.sessionCategory(usesBGM: true) == .soloAmbient)

        let service = AudioServiceImpl()
        #expect(service.usesBGM == false)
        service.playBGMTrack("track1", loop: true)
        #expect(service.usesBGM)
        service.setBGMEnabled(false)
        #expect(service.usesBGM == false)
    }
}

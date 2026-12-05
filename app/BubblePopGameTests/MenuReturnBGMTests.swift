//
//  MenuReturnBGMTests.swift
//  BubblePopGameTests
//
//  #125: ゲームオーバー直後（0.7〜1.0 秒）に「メニューへ」を押すと、BGM のフェードアウト中
//  （isPlaying == true のまま）にメニューへ戻るため、再生し直されず、フェードの最後に止まって無音のまま残っていた。
//  フェード中にメニューへ戻ったら、フェードを止めて BGM を鳴らし直す。
//

import Testing
import SwiftData
import SwiftUI
@testable import BubblePopGame

@MainActor
@Suite("メニューに戻ったときの BGM (#125)")
struct MenuReturnBGMTests {

    static func make() throws -> (GameViewModel, SpyAudioService) {
        let vm = try PopRefillTests.makeViewModel(mode: "normal")
        vm.gameSettings.bgmEnabled = true
        vm.gameSettings.bgmTrack = "track1"
        let spy = try #require(vm.audioService as? SpyAudioService)
        spy.playedTracks = []
        spy.resumeCount = 0
        return (vm, spy)
    }

    @Test("フェードアウト中にメニューへ戻ると、BGM を鳴らし直す")
    func replaysWhenFadingOut() throws {
        let (vm, spy) = try Self.make()
        spy.isPlaying = true
        spy.isFadingOut = true

        vm.resumeBGMOnMenuReturn()

        #expect(spy.playedTracks == ["track1"])
    }

    @Test("止まっていれば、BGM を鳴らす")
    func playsWhenStopped() throws {
        let (vm, spy) = try Self.make()

        vm.resumeBGMOnMenuReturn()

        #expect(spy.playedTracks == ["track1"])
        #expect(spy.resumeCount == 0)
    }

    @Test("一時停止中なら、鳴らし直さずに再開する")
    func resumesWhenPaused() throws {
        let (vm, spy) = try Self.make()
        spy.isPaused = true

        vm.resumeBGMOnMenuReturn()

        #expect(spy.playedTracks.isEmpty)
        #expect(spy.resumeCount == 1)
    }

    @Test("フェードせずに鳴っていれば、何もしない（頭から鳴り直さない）")
    func keepsPlayingWhenNotFading() throws {
        let (vm, spy) = try Self.make()
        spy.isPlaying = true

        vm.resumeBGMOnMenuReturn()

        #expect(spy.playedTracks.isEmpty)
        #expect(spy.resumeCount == 0)
    }

    @Test("本物の AudioService でも、フェード中にメニューへ戻るとフェードが止まり、鳴り続ける")
    func realServiceCancelsFadeOnMenuReturn() throws {
        let schema = Schema([GameScore.self, GameStatistics.self, GameSettings.self])
        let container = try ModelContainer(
            for: schema,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let settings = GameSettings()
        settings.bgmEnabled = true
        settings.bgmTrack = "track1"
        settings.soundEnabled = false
        settings.vibrationEnabled = false
        let service = AudioServiceImpl()
        let vm = GameViewModel(
            bubbleService: BubbleServiceImpl(screenBounds: .zero),
            audioService: service,
            effectService: EffectServiceImpl(),
            deviceService: DeviceServiceImpl(),
            performanceService: PerformanceServiceImpl(),
            scoreRepository: ScoreRepositoryImpl(modelContainer: container),
            settingsRepository: SettingsRepositoryImpl(modelContainer: container),
            statisticsRepository: StatisticsRepositoryImpl(modelContainer: container),
            gameSettings: settings
        )
        service.playBGMTrack("track1", loop: true)
        service.fadeOutBGM(duration: 1.0)
        // 前提: 実際にフェードが始まっていること
        try #require(service.isFadingOut)

        vm.resumeBGMOnMenuReturn()

        #expect(service.isFadingOut == false)
        #expect(service.isPlaying)
        service.stopAllSounds()
    }

    @Test("BGM が OFF なら、フェード中でも鳴らさない")
    func silentWhenBGMDisabled() throws {
        let (vm, spy) = try Self.make()
        vm.gameSettings.bgmEnabled = false
        spy.isPlaying = true
        spy.isFadingOut = true

        vm.resumeBGMOnMenuReturn()

        #expect(spy.playedTracks.isEmpty)
        #expect(spy.resumeCount == 0)
    }
}

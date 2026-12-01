//
//  AdConfigurationTests.swift
//  BubblePopGameTests
//
//  #107: 広告の ID は Info.plist からビルド設定ごとに読む。
//  テストはアプリをホストにした Debug で走るので、Google のテスト用の ID が読める。
//  ここから SDK の start や広告の読み込みは呼ばない（CI で通信を走らせないため）。
//

import Testing
@testable import BubblePopGame

@Suite("広告の ID の読み出し (#107)")
struct AdConfigurationTests {

    @Test("Debug のバナーのユニット ID は、Google のテスト用（固定サイズのバナー）")
    func debugBannerUnitIsGoogleTestUnit() {
        #expect(AdConfiguration.bannerAdUnitID() == "ca-app-pub-3940256099942544/2934735716")
    }

    @Test("Debug のアプリ ID は、Google のテスト用")
    func debugApplicationIdentifierIsGoogleTestApp() {
        #expect(AdConfiguration.applicationIdentifier() == "ca-app-pub-3940256099942544~1458002511")
    }
}

//
//  AdConfigurationTests.swift
//  BubblePopGameTests
//
//  #107: 広告の ID は Info.plist からビルド設定ごとに読む。
//  テストはアプリをホストにした Debug で走るので、Google のテスト用の ID が読める。
//  ここから SDK の start や広告の読み込みは呼ばない（CI で通信を走らせないため）。
//

import Testing
import GoogleMobileAds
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

    /// SDK の RequestConfiguration の代わりに値を受け取る偽物（MobileAds.shared には触れない）
    final class FakeRequestConfiguration: AdRequestConfigurationTarget {
        var ageRestrictedTreatment: AgeRestrictedTreatment = .unspecified
        var maxAdContentRating: GADMaxAdContentRating?
        var publisherPrivacyPersonalizationState: PublisherPrivacyPersonalizationState = .default
        var coarseLocationCollectionEnabled = true
    }

    @Test("子ども向けの設定: 子ども向けの扱い・内容の上限 G・パーソナライズなし・位置を集めない")
    func childSafeSettingsAreApplied() {
        let config = FakeRequestConfiguration()

        AdConfiguration.applyChildSafeSettings(to: config)

        #expect(config.ageRestrictedTreatment == .child)
        #expect(config.maxAdContentRating == .general)
        #expect(config.publisherPrivacyPersonalizationState == .disabled)
        #expect(config.coarseLocationCollectionEnabled == false)
    }

    @MainActor
    @Test("start は何度呼ばれても 1 回だけ（設定を何度開いても）")
    func startsOnlyOnce() {
        var count = 0
        let starter = AdStarter { count += 1 }

        starter.startIfNeeded()
        starter.startIfNeeded()

        #expect(count == 1)
        #expect(starter.hasStarted)
    }
}

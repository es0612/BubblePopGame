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

/// Release のアプリ ID を空に戻すと、SDK 13.13 は start を呼ばなくても起動時に落ちる
/// （2026-12-01 に Release のシミュレータで実測）。ユニットテストは Debug で走るので、
/// Release の値はビルド設定（project.pbxproj）を読んで守る。
@Suite("Release の広告 ID (#107)")
struct ReleaseAdIdentifierTests {

    /// アプリターゲットの Release のビルド設定から、キーの値を読む
    static func releaseSetting(_ key: String) throws -> String? {
        let testsDir = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        let pbxproj = testsDir.deletingLastPathComponent()
            .appendingPathComponent("BubblePopGame.xcodeproj/project.pbxproj")
        let text = try String(contentsOf: pbxproj, encoding: .utf8)
        // アプリターゲットの Release（PRODUCT_BUNDLE_IDENTIFIER = com.asapapalab.BubblePopGame を含むもの）
        let blocks = text.components(separatedBy: "isa = XCBuildConfiguration;")
        let release = try #require(blocks.first {
            $0.contains("PRODUCT_BUNDLE_IDENTIFIER = com.asapapalab.BubblePopGame;") && $0.contains("name = Release;")
        })
        for line in release.split(separator: "\n") {
            let t = line.trimmingCharacters(in: .whitespaces)
            if t.hasPrefix("\(key) = ") {
                return String(t.dropFirst(key.count + 3).dropLast()).trimmingCharacters(in: CharacterSet(charactersIn: "\""))
            }
        }
        return nil
    }

    @Test("Release のアプリ ID は空にしない（空だと起動時に落ちる）")
    func releaseApplicationIdentifierIsNotEmpty() throws {
        let value = try #require(try Self.releaseSetting("GAD_APPLICATION_IDENTIFIER"))
        #expect(value.hasPrefix("ca-app-pub-"), "Release の GAD_APPLICATION_IDENTIFIER = \"\(value)\"")
    }
}

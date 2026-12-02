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

}

/// #107: UMP（同意年齢未満のタグ）→ 子ども向け設定 → 広告の start の組み立て。
/// 本物の UMP（ConsentInformation）と MobileAds.shared は呼ばず、偽物で確かめる。
@MainActor
@Suite("UMP と広告の start (#107)")
struct AdStarterTests {

    @Test("UMP には「同意年齢未満」のタグを付けて、1 回だけ問い合わせる")
    func requestsConsentWithUnderAgeTag() {
        var tags: [Bool] = []
        let start = AdStarter.makeStart(requestConsent: { underAge, done in tags.append(underAge); done(true) },
                                        startAds: {})
        start { _ in }
        #expect(tags == [true])
    }

    @Test("広告を読み込めない（canRequestAds が false）なら、広告を start しない")
    func noAdsWhenConsentDenied() {
        var started = 0
        var result: Bool?
        let start = AdStarter.makeStart(requestConsent: { _, done in done(false) }, startAds: { started += 1 })
        start { result = $0 }
        #expect(started == 0)
        #expect(result == false)
    }

    @Test("読み込めるなら、広告を start してから完了を返す")
    func startsAdsWhenAllowed() {
        var started = 0
        var result: Bool?
        let start = AdStarter.makeStart(requestConsent: { _, done in done(true) }, startAds: { started += 1 })
        start { result = $0 }
        #expect(started == 1)
        #expect(result == true)
    }

    @Test("設定とハイスコアを続けて開いても、問い合わせは 1 回")
    func requestsConsentOnce() {
        var calls = 0
        let starter = AdStarter { done in calls += 1; done(true) }
        var results: [Bool] = []
        starter.startIfNeeded { results.append($0) }
        starter.startIfNeeded { results.append($0) }
        #expect(calls == 1)
        #expect(results == [true, true])
    }

    @Test("問い合わせの途中で来た呼び出しも、1 回目と同じ結果を受け取る")
    func waitersAllGetSameResult() {
        var calls = 0
        var pending: ((Bool) -> Void)?
        let starter = AdStarter { done in calls += 1; pending = done }
        var results: [Bool] = []
        starter.startIfNeeded { results.append($0) }
        starter.startIfNeeded { results.append($0) }
        #expect(results.isEmpty)
        pending?(true)
        #expect(calls == 1)
        #expect(results == [true, true])
    }

    @Test("失敗した後に画面を開いたら、問い合わせ直す")
    func retriesAfterFailure() {
        var calls = 0
        let starter = AdStarter { done in calls += 1; done(calls >= 2) }
        var results: [Bool] = []
        starter.startIfNeeded { results.append($0) }
        starter.startIfNeeded { results.append($0) }
        #expect(calls == 2)
        #expect(results == [false, true])
    }
}

/// Release のアプリ ID を空に戻すと、SDK 13.13 は start を呼ばなくても起動時に落ちる
/// （2026-12-01 に Release のシミュレータで実測）。ユニットテストは Debug で走るので、
/// Release の値はビルド設定（project.pbxproj）を読んで守る。
/// Xcode Cloud のテスト用マシンにはリポのファイルが無く、読めずに落ちていた（#116）。
/// そこでは飛ばし、手元と GitHub Actions の PR で守る。
@Suite("Release の広告 ID (#107)")
struct ReleaseAdIdentifierTests {

    /// このテストファイルの場所から求めた project.pbxproj
    static let pbxprojURL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .appendingPathComponent("BubblePopGame.xcodeproj/project.pbxproj")

    /// リポのファイルが読めるか（Xcode Cloud のテスト用マシンでは false）
    static var canReadProjectFile: Bool {
        FileManager.default.isReadableFile(atPath: pbxprojURL.path)
    }

    /// アプリターゲットの Release のビルド設定から、キーの値を読む
    static func releaseSetting(_ key: String) throws -> String? {
        let text = try String(contentsOf: pbxprojURL, encoding: .utf8)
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

    @Test("Release のアプリ ID は空にしない（空だと起動時に落ちる）",
          .enabled(if: canReadProjectFile, "リポのファイルが無いマシン（Xcode Cloud のテスト）では読めない"))
    func releaseApplicationIdentifierIsNotEmpty() throws {
        let value = try #require(try Self.releaseSetting("GAD_APPLICATION_IDENTIFIER"))
        #expect(value.hasPrefix("ca-app-pub-"), "Release の GAD_APPLICATION_IDENTIFIER = \"\(value)\"")
    }
}

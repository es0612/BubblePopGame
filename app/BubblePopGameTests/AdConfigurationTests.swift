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

/// #107・#115・#114: 規制の判定 → UMP（同意年齢未満のタグ）→ 広告の start の組み立てと、10 秒の打ち切り。
/// 本物の AgeRangeService・UMP（ConsentInformation）・MobileAds.shared は呼ばず、偽物で確かめる。
@MainActor
@Suite("UMP と広告の start (#107)")
struct AdStarterTests {

    /// 呼ばれた順の記録と、偽物の答え。答えが nil の段は完了を呼ばず、pending に取っておく
    @MainActor final class Recorder {
        var events: [String] = []
        var underAgeTags: [Bool] = []
        var regulations: [RegulatoryStatus?] = [.notRegulated]
        var consent: Bool? = true
        var timeoutSeconds: TimeInterval?
        var fireTimeout: (() -> Void)?
        var pendingRegulation: ((RegulatoryStatus) -> Void)?
        var pendingConsent: ((Bool) -> Void)?

        func makeStart() -> AdStarter.Start {
            AdStarter.makeStart(
                checkRegulation: { done in
                    self.events.append("regulation")
                    let answer = self.regulations.count > 1 ? self.regulations.removeFirst() : self.regulations[0]
                    if let answer { done(answer) } else { self.pendingRegulation = done }
                },
                requestConsent: { underAge, done in
                    self.events.append("consent")
                    self.underAgeTags.append(underAge)
                    if let consent = self.consent { done(consent) } else { self.pendingConsent = done }
                },
                startAds: { self.events.append("startAds") },
                scheduleTimeout: { seconds, fire in
                    self.timeoutSeconds = seconds
                    self.fireTimeout = fire
                }
            )
        }

        /// start を 1 回走らせ、完了を events に記録する
        func run() {
            makeStart()({ self.events.append("done:\($0)") })
        }
    }

    @Test("UMP には「同意年齢未満」のタグを付けて、1 回だけ問い合わせる")
    func requestsConsentWithUnderAgeTag() {
        let rec = Recorder()
        rec.run()
        #expect(rec.underAgeTags == [true])
    }

    @Test("広告を読み込めない（canRequestAds が false）なら、広告を start しない")
    func noAdsWhenConsentDenied() {
        let rec = Recorder()
        rec.consent = false
        rec.run()
        #expect(rec.events == ["regulation", "consent", "done:false"])
    }

    @Test("規制の判定 → UMP → 広告の start → 完了、の順に呼ぶ (#114)")
    func startsAdsWhenAllowed() {
        let rec = Recorder()
        rec.run()
        #expect(rec.events == ["regulation", "consent", "startAds", "done:true"])
    }

    @Test("規制ありなら、UMP にも問い合わせず、広告も start しない (#115)")
    func regulatedSkipsConsentAndAds() {
        let rec = Recorder()
        rec.regulations = [.regulated]
        rec.run()
        #expect(rec.events == ["regulation", "done:false"])
    }

    @Test("規制を判定できないときは、今までどおり広告を出す (#115)")
    func unknownRegulationStillShowsAds() {
        let rec = Recorder()
        rec.regulations = [.unknown]
        rec.run()
        #expect(rec.events == ["regulation", "consent", "startAds", "done:true"])
    }

    @Test("UMP の完了が来なければ、打ち切って false を返す (#114)")
    func timeoutWhenConsentNeverCompletes() {
        let rec = Recorder()
        rec.consent = nil
        rec.run()
        rec.fireTimeout?()
        #expect(rec.events == ["regulation", "consent", "done:false"])
    }

    @Test("打ち切った後に UMP の完了が届いても、広告の start も 2 回目の完了も無い")
    func lateConsentAfterTimeoutIsIgnored() {
        let rec = Recorder()
        rec.consent = nil
        rec.run()
        rec.fireTimeout?()
        rec.pendingConsent?(true)
        #expect(rec.events == ["regulation", "consent", "done:false"])
    }

    @Test("判定の完了が打ち切りより遅ければ、UMP には問い合わせない")
    func lateRegulationAfterTimeoutSkipsConsent() {
        let rec = Recorder()
        rec.regulations = [nil]
        rec.run()
        rec.fireTimeout?()
        rec.pendingRegulation?(.notRegulated)
        #expect(rec.events == ["regulation", "done:false"])
    }

    @Test("完了した後に打ち切りの時間が来ても、何も起きない")
    func timeoutAfterCompletionDoesNothing() {
        let rec = Recorder()
        rec.run()
        rec.fireTimeout?()
        #expect(rec.events == ["regulation", "consent", "startAds", "done:true"])
    }

    @Test("打ち切りは 10 秒")
    func timeoutIsTenSeconds() {
        let rec = Recorder()
        rec.run()
        #expect(rec.timeoutSeconds == 10)
    }

    @Test("規制ありで止まった後、次に開いたときにもう一度判定する")
    func regulatedIsCheckedAgainOnNextOpen() {
        let rec = Recorder()
        rec.regulations = [.regulated, .notRegulated]
        let starter = AdStarter(start: rec.makeStart())
        var results: [Bool] = []
        starter.startIfNeeded { results.append($0) }
        starter.startIfNeeded { results.append($0) }
        #expect(results == [false, true])
        #expect(rec.events.filter { $0 == "regulation" }.count == 2)
        #expect(rec.events.filter { $0 == "startAds" }.count == 1)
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

    @Test("Release のバナーのユニット ID は、AdMob で作った本番の値（#107 手順 2）",
          .enabled(if: canReadProjectFile, "リポのファイルが無いマシン（Xcode Cloud のテスト）では読めない"))
    func releaseBannerUnitIsProductionUnit() throws {
        let value = try #require(try Self.releaseSetting("GAD_BANNER_AD_UNIT_ID"))
        #expect(value == "ca-app-pub-9706471521661305/3104318552", "Release の GAD_BANNER_AD_UNIT_ID = \"\(value)\"")
    }
}

//
//  BannerAdViewTests.swift
//  BubblePopGameTests
//
//  #107: バナーを出すかどうかの判定。View は描かない（描くと SDK の start と通信が走るため）。
//  - ユニット ID が空（本番のユニットを作る前の Release）なら出さない
//  - ストアのスクショを撮るとき（DEBUG の --screenshot）は出さない
//

import Testing
@testable import BubblePopGame

@MainActor
@Suite("バナーを出すかどうか (#107)")
struct BannerAdViewTests {

    static let unitID = "ca-app-pub-0000000000000000/1111111111"
    static let appID = "ca-app-pub-0000000000000000~2222222222"

    @Test("広告ユニットの ID が空なら出さない")
    func hiddenWhenUnitIDEmpty() {
        #expect(BannerAdView.shouldShow(adUnitID: "", applicationID: Self.appID, suppressed: false) == false)
    }

    @Test("アプリ ID が空なら出さない（ただし空のアプリ ID は SDK が起動時に落とすので、Release では空にしない）")
    func hiddenWhenAppIDEmpty() {
        #expect(BannerAdView.shouldShow(adUnitID: Self.unitID, applicationID: "", suppressed: false) == false)
    }

    @Test("ストアのスクショを撮るときは出さない")
    func hiddenForScreenshots() {
        #expect(BannerAdView.shouldShow(adUnitID: Self.unitID, applicationID: Self.appID, suppressed: true) == false)
    }

    @Test("両方の ID があり、スクショ撮影中でなければ出す")
    func shownWhenConfigured() {
        #expect(BannerAdView.shouldShow(adUnitID: Self.unitID, applicationID: Self.appID, suppressed: false))
    }
}

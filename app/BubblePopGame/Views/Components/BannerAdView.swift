//
//  BannerAdView.swift
//  BubblePopGame
//
//  #107: 設定画面とハイスコア画面の下に出す、固定サイズ（320×50）のバナー。
//  - ユニット ID が空なら何も描かない（2026-12-02 から Release にも本番のユニットが入っている）。
//    アプリ ID は空にできない（SDK が起動時に落ちる。AdConfiguration.swift を参照）
//  - ストアのスクショを撮るとき（DEBUG の --screenshot）は描かない
//  - SDK の start は、最初にバナーを描くときに AdStarter が行う。読み込めたら以後は呼ばず、
//    だめなら次に開いたときに問い合わせ直す
//

import SwiftUI
import GoogleMobileAds

struct BannerAdView: View {
    /// ストアのスクショ撮影中は true（ContentView の --screenshot の分岐で入れる）
    @MainActor static var isSuppressedForScreenshots = false

    static func shouldShow(adUnitID: String, applicationID: String, suppressed: Bool) -> Bool {
        !adUnitID.isEmpty && !applicationID.isEmpty && !suppressed
    }

    var body: some View {
        let adUnitID = AdConfiguration.bannerAdUnitID()
        if Self.shouldShow(adUnitID: adUnitID,
                           applicationID: AdConfiguration.applicationIdentifier(),
                           suppressed: Self.isSuppressedForScreenshots) {
            BannerAdRepresentable(adUnitID: adUnitID)
                .frame(width: 320, height: 50)
        }
    }
}

private struct BannerAdRepresentable: UIViewRepresentable {
    let adUnitID: String

    func makeUIView(context: Context) -> BannerView {
        let banner = BannerView(adSize: AdSizeBanner)
        banner.adUnitID = adUnitID
        // UMP の問い合わせと広告の start が終わり、読み込んでよいときだけ読み込む
        AdStarter.shared.startIfNeeded { [weak banner] allowed in
            guard allowed, let banner else { return }
            banner.load(Request())
        }
        return banner
    }

    func updateUIView(_ uiView: BannerView, context: Context) {}
}

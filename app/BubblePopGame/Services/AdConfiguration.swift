//
//  AdConfiguration.swift
//  BubblePopGame
//
//  #107: 広告の設定。ID は Info.plist（app/BubblePopGame/Info.plist）から
//  ビルド設定ごとに読む。Debug は Google のテスト用の ID、Release は本番の ID。
//  ⚠️ アプリ ID は空にできない: SDK 13.13 は start を呼ばなくても起動時に ID を確かめ、
//  空だと落ちる（2026-12-01 に実測。ReleaseAdIdentifierTests で守る）。
//  空にしてよいのはユニット ID だけで、空なら広告を出さない（Release の本番のユニットは 2026-12-02 に入れた。#107 手順 2）。
//

import Foundation
import GoogleMobileAds

/// 子ども向けの設定を入れる先。SDK の RequestConfiguration と、テストの偽物が適合する
protocol AdRequestConfigurationTarget: AnyObject {
    var ageRestrictedTreatment: AgeRestrictedTreatment { get set }
    var maxAdContentRating: GADMaxAdContentRating? { get set }
    var publisherPrivacyPersonalizationState: PublisherPrivacyPersonalizationState { get set }
    var coarseLocationCollectionEnabled: Bool { get set }
}

extension RequestConfiguration: AdRequestConfigurationTarget {}

enum AdConfiguration {
    /// バナーの広告ユニット ID。キーが無いときは空文字
    static func bannerAdUnitID(in bundle: Bundle = .main) -> String {
        string(for: "GADBannerAdUnitID", in: bundle)
    }

    /// AdMob のアプリ ID。キーが無いときは空文字
    static func applicationIdentifier(in bundle: Bundle = .main) -> String {
        string(for: "GADApplicationIdentifier", in: bundle)
    }

    /// すべての広告リクエストを子ども向けにする（Google の説明: developers.google.com/admob/ios/targeting）。
    /// 子ども向けの扱い・内容の上限 G・パーソナライズなし。位置の許可は求めていないが、念のため位置も集めない
    static func applyChildSafeSettings(to target: AdRequestConfigurationTarget) {
        target.ageRestrictedTreatment = .child
        target.maxAdContentRating = .general
        target.publisherPrivacyPersonalizationState = .disabled
        target.coarseLocationCollectionEnabled = false
    }

    private static func string(for key: String, in bundle: Bundle) -> String {
        bundle.object(forInfoDictionaryKey: key) as? String ?? ""
    }
}

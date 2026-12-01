//
//  AdConfiguration.swift
//  BubblePopGame
//
//  #107: 広告の設定。ID は Info.plist（app/BubblePopGame/Info.plist）から
//  ビルド設定ごとに読む。Debug は Google のテスト用の ID、Release は本番の ID。
//  ID が空なら広告を出さない（本番 ID を作る前の Release でも壊れないように）。
//

import Foundation

enum AdConfiguration {
    /// バナーの広告ユニット ID。キーが無いときは空文字
    static func bannerAdUnitID(in bundle: Bundle = .main) -> String {
        string(for: "GADBannerAdUnitID", in: bundle)
    }

    /// AdMob のアプリ ID。キーが無いときは空文字
    static func applicationIdentifier(in bundle: Bundle = .main) -> String {
        string(for: "GADApplicationIdentifier", in: bundle)
    }

    private static func string(for key: String, in bundle: Bundle) -> String {
        bundle.object(forInfoDictionaryKey: key) as? String ?? ""
    }
}

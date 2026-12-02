//
//  RegulatoryCheck.swift
//  BubblePopGame
//
//  #115: テキサス州法 SB 2420 などの規制がある人には、広告を start しない。
//  iOS 26.4 以上の AgeRangeService.requiredRegulatoryFeatures が 1 つ以上なら「規制あり」。
//  どの種類かは見ない（Apple の見本の isComplianceRequired = !isEmpty と同じ）。
//  26.4 未満と、判定がエラーのときは「不明」として、今までどおり広告を出す（2026-12-02 の PO の回答）。
//  誰にもダイアログは出さない（requestAgeRange・保護者への承認は使わない）。
//  使うには entitlement com.apple.developer.declared-age-range が要る（BubblePopGame.entitlements）。
//

import DeclaredAgeRange
import os

/// 規制の判定の結果
enum RegulatoryStatus: Equatable {
    case regulated
    case notRegulated
    case unknown

    /// 広告を止めるか（規制ありのときだけ）
    var blocksAds: Bool { self == .regulated }
}

enum RegulatoryCheck {
    /// Release でも端末に残るログ（.notice 以上）。判定のエラーで黙って広告が出ていないかを、実機の Console で読むため
    private static let logger = Logger(subsystem: "com.asapapalab.BubblePopGame", category: "RegulatoryCheck")

    /// 規制の件数を結果に写す。nil は判定できなかったとき
    static func status(featureCount: Int?) -> RegulatoryStatus {
        guard let featureCount else { return .unknown }
        return featureCount > 0 ? .regulated : .notRegulated
    }

    /// 今の利用者の規制を判定する。完了はメインアクターで呼ぶ
    @MainActor
    static func current(completion: @escaping (RegulatoryStatus) -> Void) {
        guard #available(iOS 26.4, *) else {
            debugLog("規制の判定: iOS 26.4 未満なので unknown")
            completion(.unknown)
            return
        }
        Task { @MainActor in
            do {
                let features = try await AgeRangeService.shared.requiredRegulatoryFeatures
                let result = status(featureCount: features.count)
                logger.notice("規制の判定: \(features.count, privacy: .public) 件 → \(String(describing: result), privacy: .public)")
                completion(result)
            } catch {
                logger.error("規制の判定: エラー \(String(describing: error), privacy: .public) → unknown")
                completion(.unknown)
            }
        }
    }
}

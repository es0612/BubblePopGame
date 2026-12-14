//
//  GameMode.swift
//  BubblePopGame
//
//  Created on 2025/07/19
//

import Foundation

enum GameMode: String, CaseIterable, Codable {
    case normal = "normal"
    case numbered = "numbered"
    /// 時間で終わらず、記録も残さない遊び方（#93）
    case relax = "relax"
}
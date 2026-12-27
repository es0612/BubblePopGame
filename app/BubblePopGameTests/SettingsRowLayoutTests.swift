//
//  SettingsRowLayoutTests.swift
//  BubblePopGameTests
//
//  Issue #151: iPhone の幅で、設定の選択肢の文字が切れる
//

import SwiftUI
import Testing
import UIKit
@testable import BubblePopGame

@MainActor
@Suite("設定の行の並べ方 (Issue #151)")
struct SettingsRowLayoutTests {

    /// iPhone 17 Pro（幅 402pt）で設定の行に渡る幅。画面の左右の余白 20pt ずつを引いた値
    private let phoneRowWidth: CGFloat = 362
    /// iPad では項目名と選択肢が 1 行に収まる
    private let padRowWidth: CGFloat = 900

    private func height(of row: some View, width: CGFloat) -> CGFloat {
        let sized = row.environment(\.dynamicTypeSize, .large)
        return UIHostingController(rootView: sized)
            .sizeThatFits(in: CGSize(width: width, height: 2000)).height
    }

    private func segmentedRow(title: String, options: [String]) -> some View {
        SettingsRow(icon: "gamecontroller.fill", title: title, iconColor: .purple) {
            Picker(title, selection: .constant(options[0])) {
                ForEach(options, id: \.self) { Text($0).tag($0) }
            }
            .pickerStyle(.segmented)
        }
    }

    @Test("選択肢が 1 行に収まらない iPhone の幅では、項目名の下の段に置く", arguments: [
        ("ゲームモード", ["通常モード", "数字順モード"]),
        ("Game Mode", ["Normal Mode", "Numbered Mode"]),
        ("BGM選択", ["トラック1", "トラック2", "トラック3"]),
        ("BGM Selection", ["Track 1", "Track 2", "Track 3"])
    ])
    func segmentedPickerMovesBelowTitleOnPhone(title: String, options: [String]) {
        let row = segmentedRow(title: title, options: options)
        let phone = height(of: row, width: phoneRowWidth)
        let pad = height(of: row, width: padRowWidth)
        #expect(phone > pad + 20, "iPhone \(phone)pt / iPad \(pad)pt")
    }

    /// iPhone SE（幅 375pt）で設定の行に渡る幅
    private let smallPhoneRowWidth: CGFloat = 335

    @Test("項目名が長い行のスライダーは、縮めずに下の段に置く", arguments: [
        "Level Progression Interval", "Speed Bonus Multiplier", "スピードボーナス倍率"
    ])
    func sliderMovesBelowLongTitleOnSmallPhone(title: String) {
        let row = SettingsRow(icon: "timer.square", title: title, iconColor: .orange) {
            Slider(value: .constant(20), in: 10...30)
                .settingsSliderWidth()
        }
        let phone = height(of: row, width: smallPhoneRowWidth)
        let pad = height(of: row, width: padRowWidth)
        #expect(phone > pad + 20, "iPhone SE \(phone)pt / iPad \(pad)pt")
    }

    @Test("1 行に収まるスイッチの行は、iPhone の幅でも 1 行のまま")
    func toggleRowStaysOnOneLineOnPhone() {
        let row = SettingsRow(icon: "music.note", title: "BGM", iconColor: .green) {
            Toggle("", isOn: .constant(true))
        }
        let phone = height(of: row, width: phoneRowWidth)
        let pad = height(of: row, width: padRowWidth)
        #expect(abs(phone - pad) < 1, "iPhone \(phone)pt / iPad \(pad)pt")
    }
}

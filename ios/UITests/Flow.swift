import XCTest
final class Flow:XCTestCase {
    func testLocalizedSettings() {
        let app = XCUIApplication()
        for (language, settings, spoken) in [("en", "Settings", "Spoken language"), ("zh-Hant", "設置", "聽寫語言"),
            ("ja", "設定", "音声入力の言語"),
            ("ko", "설정", "받아쓰기 언어"),
            ("es", "Ajustes", "Idioma de dictado"),
            ("pt", "Ajustes", "Idioma do ditado"),
            ("fr", "Réglages", "Langue de dictée"),
            ("de", "Einstellungen", "Diktiersprache"),
            ("ru", "Настройки", "Язык диктовки")] {
            app.launchArguments = ["-testMac", "-fixtureVoice", "-AppleLanguages", "(\(language))"]
            app.launch()
            let button = app.buttons[settings]
            XCTAssertTrue(button.waitForExistence(timeout: 5))
            button.tap()
            let label = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", spoken)).firstMatch
            XCTAssertTrue(label.waitForExistence(timeout: 5))
            app.terminate()
        }
    }

    func testWindowsDictationSettings() {
        let app = XCUIApplication()
        for ready in [false, true] {
            app.launchArguments = ["-testMac", "-fixtureWindows", "-AppleLanguages", "(en)", "-windowsWhisper", "YES", "-autoSend", "YES"]
            if ready { app.launchArguments.append("-fixtureReady") }
            app.launch()
            XCTAssertTrue(app.buttons["Send"].waitForExistence(timeout: 10))
            app.buttons["Settings"].tap()
            XCTAssertTrue(app.staticTexts["Windows supports manual send only"].waitForExistence(timeout: 5))
            XCTAssertFalse(app.switches["autoSend"].exists)
            let hint = ready ? "whisper.cpp" : "Download Whisper Base"
            let message = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", hint)).firstMatch
            XCTAssertTrue(message.waitForExistence(timeout: 5))
            app.terminate()
        }
    }

    func testRemote() {
        let app=XCUIApplication()
        app.launchArguments=["-testMac","-fixtureVoice","-AppleLanguages","(zh-Hans)"]
        app.launch()
        func contains(_ text:String)->Bool{
            app.descendants(matching:.any).matching(NSPredicate(format:"label CONTAINS %@",text)).firstMatch.waitForExistence(timeout:10)
        }
        XCTAssertTrue(contains("模拟 Mac"))
        let mic=app.buttons["mic"]
        XCTAssertTrue(mic.isHittable)
        let wasAuto = !app.buttons["发送"].exists
        func toggleAuto() {
            app.buttons["设置"].tap()
            app.switches["autoSend"].firstMatch.coordinate(withNormalizedOffset: CGVector(dx:0.92,dy:0.5)).tap()
            app.buttons["完成"].tap()
        }
        if wasAuto {toggleAuto()}
        let y=mic.frame.midY
        mic.press(forDuration:1.2)
        XCTAssertTrue(contains("收到回传 · 模拟语音草稿"))
        XCTAssertEqual(app.textViews["draft"].value as? String,"模拟语音草稿")
        app.buttons["key-0"].tap()
        XCTAssertTrue(contains("Cmd+Z"))
        XCTAssertFalse(app.buttons["CLI 撤销 · F7"].exists)
        XCTAssertFalse(app.buttons["清空 CLI"].exists)
        app.buttons["发送"].tap()
        XCTAssertTrue(contains("已发送按键 · Enter"))
        app.buttons["设置"].tap()
        app.buttons["左侧"].tap()
        app.buttons["完成"].tap()
        XCTAssertLessThan(app.buttons["发送"].frame.midX,mic.frame.midX)
        app.buttons["设置"].tap()
        app.switches["autoSend"].firstMatch.coordinate(withNormalizedOffset: CGVector(dx:0.92,dy:0.5)).tap()
        app.buttons["完成"].tap()
        XCTAssertTrue(app.buttons["发送"].waitForNonExistence(timeout:3))
        mic.press(forDuration:1.2)
        XCTAssertTrue(contains("已自动回车 · 模拟语音草稿"))
        app.buttons["设置"].tap()
        app.switches["autoSend"].firstMatch.coordinate(withNormalizedOffset: CGVector(dx:0.92,dy:0.5)).tap()
        app.buttons["右侧"].tap()
        app.buttons["完成"].tap()
        XCTAssertGreaterThan(app.buttons["发送"].frame.midX,mic.frame.midX)
        app.buttons["更多"].tap()
        XCTAssertEqual(mic.frame.midY,y,accuracy:2)
        app.buttons["key-7"].tap()
        XCTAssertTrue(contains("收到回传 · 继续执行"))
        app.buttons["收起"].tap()
        app.buttons["编辑"].tap()
        app.buttons["key-0"].tap()
        XCTAssertTrue(contains("替换按键"))
        app.textFields["keyName"].tap()
        app.textFields["keyName"].typeText("1")
        app.buttons["保存"].tap()
        XCTAssertTrue(contains("撤销1"))
        app.terminate();app.launch()
        XCTAssertTrue(contains("撤销1"))
        app.buttons["编辑"].tap()
        XCTAssertTrue(app.buttons["addKey"].exists)
        app.buttons["key-0"].tap()
        app.switches["hideKey"].firstMatch.coordinate(withNormalizedOffset: CGVector(dx:0.92,dy:0.5)).tap()
        app.buttons["保存"].tap()
        app.buttons["完成"].tap()
        XCTAssertFalse(app.buttons["key-0"].exists)
        app.buttons["编辑"].tap();app.buttons["key-0"].tap()
        app.buttons["恢复默认"].tap();app.buttons["保存"].tap()
        XCTAssertTrue(app.buttons["key-0"].exists)
        app.buttons["完成"].tap()
        if wasAuto {toggleAuto()}
    }
}

final class VocabularyTests:XCTestCase {
    func testNormalizedRequest() {
        let value = Vocabulary(" Nuxt \r\n\n声键\nNuxt\u{2028}SwiftUI \n")
        XCTAssertEqual(value.lines, "Nuxt\n声键\nSwiftUI")
        let payload = value.audioRequest(Data([42]), language:"zh")
        XCTAssertEqual(payload, ["op":"audio", "value":"Kg==", "speechLang":"zh", "vocabulary":"Nuxt, 声键, SwiftUI"])
        XCTAssertNil(Vocabulary(" \n ").audioRequest(Data(), language:"en")["vocabulary"])
    }

    func testValidation() {
        let exact = String(repeating:"云", count:65) + "\nabc"
        XCTAssertEqual(Vocabulary(exact).bytes, 200)
        XCTAssertTrue(Vocabulary(exact).valid)
        for raw in [exact + "x", "<|endoftext|>", "ok\tbad", "abc\0def"] {
            let value = Vocabulary(raw)
            XCTAssertFalse(value.valid)
            XCTAssertNil(value.audioRequest(Data(), language:"en")["vocabulary"])
        }
    }
}

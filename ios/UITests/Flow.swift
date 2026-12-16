import XCTest
final class Flow:XCTestCase {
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
        app.buttons["CLI 撤销 · F7"].tap()
        XCTAssertTrue(contains("已发送按键 · F7"))
        app.buttons["清空 CLI"].tap()
        app.buttons["取消"].tap()
        app.buttons["清空 CLI"].tap()
        app.buttons["清空草稿"].tap()
        XCTAssertTrue(contains("已发送按键 · Ctrl+C"))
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
        app.buttons["编辑"].tap();app.buttons["key-0"].tap()
        app.buttons["恢复默认"].tap();app.buttons["保存"].tap()
        app.buttons["完成"].tap()
        if wasAuto {toggleAuto()}
    }
}

import Testing
@testable import Burrow

struct ReportTextTests {
    @Test func displayDoesNotChangeRawReports() {
        AppLanguage.$override.withValue(.simplifiedChinese) {
            #expect(ReportText.display("User essentials") == "用户文件")
            #expect(ReportText.display("152 items in 5 categories") == "共 5 类，152 项")
            #expect(ReportText.display("/Users/test/My cache") == "/Users/test/My cache")
            #expect(ReportText.display("12 unchanged | 3 skipped | 2 unavailable") == "12 项无变化 · 3 项已跳过 · 2 项不可用")
            #expect(QuickReply.options(for: "Remove 2 apps  Enter confirm, ESC cancel").first?.displayLabel == "移除")
            #expect(QuickReply.options(for: "Remove 2 apps  Enter confirm, ESC cancel").first?.keys == "\r")
        }
        AppLanguage.$override.withValue(.english) {
            #expect(ReportText.display("User essentials") == "User essentials")
            #expect(QuickReply.options(for: "Remove 2 apps  Enter confirm, ESC cancel").first?.displayLabel == "Remove")
            #expect(Page.settings.title == "Settings")
        }
    }

    @Test func systemLanguageAndOverrides() {
        #expect(AppLanguage.system.resolved(preferred: ["zh-Hans-CN"]) == .simplifiedChinese)
        #expect(AppLanguage.system.resolved(preferred: ["zh-CN"]) == .simplifiedChinese)
        #expect(AppLanguage.system.resolved(preferred: ["fr-FR"]) == .english)
        #expect(AppLanguage.english.resolved(preferred: ["zh-CN"]) == .english)
        #expect(AppLanguage.simplifiedChinese.resolved(preferred: ["en"]) == .simplifiedChinese)
        AppLanguage.$override.withValue(.simplifiedChinese) {
            #expect(Page.settings.title == "设置")
        }
    }
}

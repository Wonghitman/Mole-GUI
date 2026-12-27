import Testing
@testable import Burrow

struct ReportTextTests {
    @Test func displayDoesNotChangeRawReports() {
        #expect(ReportText.display("User essentials") == "用户文件")
        #expect(ReportText.display("152 items in 5 categories") == "共 5 类，152 项")
        #expect(ReportText.display("/Users/test/My cache") == "/Users/test/My cache")
        #expect(ReportText.display("12 unchanged | 3 skipped | 2 unavailable") == "12 项无变化 · 3 项已跳过 · 2 项不可用")
        #expect(QuickReply.options(for: "Remove 2 apps  Enter confirm, ESC cancel").first?.displayLabel == "移除")
        #expect(QuickReply.options(for: "Remove 2 apps  Enter confirm, ESC cancel").first?.keys == "\r")
    }
}

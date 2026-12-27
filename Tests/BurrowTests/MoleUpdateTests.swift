import Foundation
import Testing
@testable import Burrow

struct MoleUpdateTests {
    @Test func updateSources() throws {
        let engine = MoleEngine(root: URL(fileURLWithPath: "/opt/homebrew/Cellar/mole/1.78.0/libexec"),
                                version: "1.78.0", homebrew: true)
        #expect(MoleUpgrade.brewURL(for: engine)?.path == "/opt/homebrew/bin/brew")
        let formula = Data(#"{"versions":{"stable":"1.79.0"}}"#.utf8)
        #expect(try MoleRelease.available(formula, engine: engine) == "1.79.0")
        let current = Data(#"{"versions":{"stable":"1.78.0"}}"#.utf8)
        #expect(try MoleRelease.available(current, engine: engine) == nil)
        let bundled = MoleEngine(root: engine.root, version: "1.65.0", homebrew: false)
        #expect(MoleUpgrade.brewURL(for: bundled) == nil)
        #expect(try MoleRelease.available(Data(#"{"tag_name":"V1.78.0"}"#.utf8), engine: bundled) == "1.78.0")
    }

    @Test func mockUpgradeCommand() throws {
        let fm = FileManager.default
        let folder = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: folder) }
        let stub = folder.appendingPathComponent("brew")
        func makeStub(_ script: String) throws {
            try ("#!/bin/sh\n" + script).write(to: stub, atomically: true, encoding: .utf8)
            try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: stub.path)
        }
        try makeStub(#"test "$*" = 'upgrade --formula mole' && test "$HOMEBREW_NO_INSTALL_CLEANUP" = 1"#)
        try MoleUpgrade.execute(brew: stub)
        try makeStub("echo 'Error: pinned' >&2; exit 1")
        #expect(throws: MoleError.self) { try MoleUpgrade.execute(brew: stub) }
    }

    @Test func finderRefreshIsOptionalOnlyWhenAlone() {
        let text = """
        Optimize
        ○ DRY RUN MODE, No files will be modified
        ✓ No sustained high-CPU bottleneck detected
        ➤ Finder Cache Refresh
          ○ QuickLook thumbnails refreshed
          ○ Icon services cache rebuilt
        ➤ Shared File Lists
          - Shared file lists not readable (check directory permissions and Full Disk Access)
        ========
        Would apply 1 optimizations
        13 unchanged | 3 skipped | 2 unavailable
        ========
        """
        let report = SectionReport.parseOptimization(text)
        #expect(report.onlyFinderRefresh)
        #expect(report.sections.count == 2)
        #expect(report.notes.count == 1)
        #expect(report.sections.last?.items.first?.kind == .skipped)
        #expect(!SectionReport.parseOptimization(text.replacingOccurrences(of: "apply 1", with: "apply 2")).onlyFinderRefresh)
        #expect(!SectionReport.parseOptimization(text.replacingOccurrences(of: "Finder Cache Refresh", with: "Other")).onlyFinderRefresh)
        #expect(!SectionReport.parseOptimization(text.replacingOccurrences(of: "Would apply", with: "Unknown")).onlyFinderRefresh)
        #expect(SectionReport.parse(text).sections.isEmpty)
    }
}

extension MoleUpdateTests {
    @Test func startupChecksAreQuietUnlessNewer() {
        #expect(MoleUpdateState.checked(latest: nil, atLaunch: true) == .idle)
        #expect(MoleUpdateState.checked(latest: nil, atLaunch: false) == .message(tr("Mole is up to date.", "当前引擎已是最新版本")))
        let state = MoleUpdateState.checked(latest: "1.79.0", atLaunch: true)
        #expect(state == .available("1.79.0"))
        #expect(!state.running)
    }
}

import Foundation
import Testing
@testable import Burrow

struct MoleEngineTests {
    @Test func preferHomebrewAndRecoverFromMissingFiles() throws {
        let fm = FileManager.default
        let prefix = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let fallback = MoleEngine(root: prefix.appendingPathComponent("bundled"), version: "1.65.0", homebrew: false)
        func select() -> MoleEngine { .select(prefixes: [prefix], fallback: fallback) }
        #expect(select() == fallback)
        let keg = prefix.appendingPathComponent("Cellar/mole/1.78.0_1")
        let root = keg.appendingPathComponent("libexec")
        try fm.createDirectory(at: root.appendingPathComponent("lib/core"), withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: prefix) }
        try fm.createDirectory(at: root.appendingPathComponent("bin"), withIntermediateDirectories: true)
        try fm.createDirectory(at: prefix.appendingPathComponent("opt"), withIntermediateDirectories: true)
        let link = prefix.appendingPathComponent("opt/mole")
        try fm.createSymbolicLink(at: link, withDestinationURL: keg)
        try Data("{}".utf8).write(to: keg.appendingPathComponent("INSTALL_RECEIPT.json"))
        for file in ["mole", "bin/status-go", "bin/analyze-go", "lib/core/common.sh",
                     "bin/clean.sh", "bin/optimize.sh", "bin/purge.sh", "bin/uninstall.sh",
                     "bin/slim.sh", "bin/installer.sh", "bin/touchid.sh", "bin/analyze.sh", "bin/status.sh"] {
            try Data("#!/bin/bash\nexit 0\n".utf8).write(to: root.appendingPathComponent(file))
            try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: root.appendingPathComponent(file).path)
        }
        #expect(select() == fallback)
        try Data().write(to: root.appendingPathComponent("lib/core/app_protection.sh"))
        #expect(select().homebrew)
        #expect(select().version == "1.78.0")
        #expect(select().root.path == root.resolvingSymlinksInPath().path)
        try fm.setAttributes([.posixPermissions: 0o644], ofItemAtPath: root.appendingPathComponent("mole").path)
        #expect(select() == fallback)
        try fm.removeItem(at: link)
        #expect(select() == fallback)
    }
}

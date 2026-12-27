import Foundation

enum MoleUpdateState: Equatable {
    case idle, checking, available(String), updating(String), message(String)
    static func checked(latest: String?, atLaunch: Bool) -> Self {
        if let latest { return .available(latest) }
        return atLaunch ? .idle : .message(tr("Mole is up to date.", "当前引擎已是最新版本"))
    }

    var running: Bool {
        if case .updating = self { return true }
        return false
    }
}

enum MoleUpgrade {
    static func brewURL(for engine: MoleEngine) -> URL? {
        guard engine.homebrew else { return nil }
        // <prefix>/Cellar/mole/<version>/libexec
        var prefix = engine.root
        for _ in 0..<4 { prefix.deleteLastPathComponent() }
        return prefix.appendingPathComponent("bin/brew")
    }

    static func run(engine: MoleEngine, target: String) async -> String {
        guard engine == Mole.engine, let brew = brewURL(for: engine),
              FileManager.default.isExecutableFile(atPath: brew.path) else {
            return tr("Homebrew or Mole changed. Check again.", "Homebrew 或 Mole 已变化，请重新检查")
        }
        return await Task.detached(priority: .utility) {
            do {
                try execute(brew: brew)
                let current = Mole.engine
                guard current.homebrew else { return tr("Homebrew is unavailable. Using bundled Mole.", "Homebrew 版不可用，已回退到内置版") }
                guard try MoleRelease(tag_name: target).newerVersion(than: current.version) == nil
                else { return tr("Mole did not update. Check your Homebrew source and pinned versions.", "尚未更新至目标版本，请检查 Homebrew 源或版本锁定") }
                return tr("Updated to Mole ", "已更新至 Mole ") + current.version
            } catch {
                return tr("Update failed. ", "更新失败，") + error.localizedDescription
            }
        }.value
    }

    static func execute(brew: URL) throws {
        let process = Process()
        process.executableURL = brew
        process.arguments = ["upgrade", "--formula", "mole"]
        var env = Mole.environment(tty: false)
        env["PATH"] = brew.deletingLastPathComponent().path + ":/usr/bin:/bin:/usr/sbin:/sbin"
        env["HOMEBREW_NO_INSTALL_CLEANUP"] = "1"
        env["HOMEBREW_NO_INSTALLED_DEPENDENTS_CHECK"] = "1"
        process.environment = env
        process.currentDirectoryURL = FileManager.default.homeDirectoryForCurrentUser
        process.standardInput = FileHandle.nullDevice
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        try process.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus != 0 else { return }
        let lines = TerminalText.lines(String(decoding: data, as: UTF8.self))
        let reason = lines.last(where: { $0.hasPrefix("Error:") }) ?? lines.last ?? tr("Homebrew exit code \(process.terminationStatus)", "Homebrew 退出码 \(process.terminationStatus)")
        throw MoleError(code: process.terminationStatus, message: String(reason.prefix(220)))
    }
}

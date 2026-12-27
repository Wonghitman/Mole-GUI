import SwiftUI

/// One short, non-activating reminder, including when login starts Burrow hidden.
@MainActor
final class MoleUpdateNotice {
    static let preference = "checkMoleAtLaunch"
    static var enabled: Bool { UserDefaults.standard.object(forKey: preference) as? Bool ?? true }

    private var panel: NSPanel?

    func show(current: String, latest: String, open: @escaping () -> Void) {
        hide()
        guard let screen = NSScreen.main?.visibleFrame else { return }
        let view = MoleUpdateCard(current: current, latest: latest, open: { [weak self] in
            self?.hide()
            open()
        }, close: { [weak self] in self?.hide() })
        let host = NSHostingView(rootView: view.burrowAppearance())
        host.frame.size = host.fittingSize
        let panel = NSPanel(contentRect: host.frame, styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        panel.contentView = host
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.setFrameOrigin(NSPoint(x: screen.maxX - host.frame.width - 14,
                                     y: screen.maxY - host.frame.height - 12))
        self.panel = panel
        panel.orderFrontRegardless()
        Task { [weak self, weak panel] in
            try? await Task.sleep(for: .seconds(12))
            if self?.panel === panel { self?.hide() }
        }
    }

    func hide() {
        panel?.orderOut(nil)
        panel = nil
    }
}

struct MoleUpdateCard: View {
    let current: String
    let latest: String
    let open: () -> Void
    let close: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            BurrowMark().frame(width: 32, height: 32)
            VStack(alignment: .leading, spacing: 4) {
                Text(tr("Mole update available", "Mole 有新版本")).font(.system(size: 14, weight: .semibold))
                Text("\(current) → \(latest)").font(.system(size: 12)).foregroundStyle(Theme.secondaryText)
            }
            Spacer()
            Button(tr("View update", "查看更新"), action: open).buttonStyle(.pillSecondary)
            Button(action: close) { Image(systemName: "xmark").font(.system(size: 12)) }
                .buttonStyle(.plain).accessibilityLabel(tr("Dismiss", "关闭提醒"))
        }
        .foregroundStyle(Theme.primaryText)
        .padding(16).frame(width: 364)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

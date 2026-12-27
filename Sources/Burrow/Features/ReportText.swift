import Foundation

/// Translate only after parsing. Keep unknown diagnostics, file paths and CLI input intact.
enum ReportText {
    private static let terms = [
        "User essentials": "用户文件", "App caches": "应用缓存", "Browsers": "浏览器",
        "Cloud & Office": "云服务与办公", "Developer tools": "开发工具", "Apps & utilities": "应用与实用工具",
        "Virtualization": "虚拟化", "Application Support": "应用支持文件", "App leftovers": "应用残留",
        "Apple Silicon updates": "Apple 芯片系统更新", "Device backups & firmware": "设备备份与固件",
        "Time Machine": "时间机器", "Large files": "大文件", "Project artifacts": "项目构建产物",
        "Build artifacts": "构建目录", "User app cache": "用户应用缓存", "User app logs": "用户应用日志",
        "Trash": "废纸篓", "Nothing to clean": "无需清理", "Grant Full Disk Access to Burrow": "请授予 Burrow 完全磁盘访问权限",
        "macOS Help system cache": "macOS 帮助缓存", "would clean": "可清理",
        "Xcode unavailable simulators": "Xcode 不可用的模拟器", "simctl could not be resolved": "找不到 simctl",
        "Swift package manager library cache": "Swift 包管理器缓存", "Clang module cache": "Clang 模块缓存",
        "No sustained high-CPU bottleneck detected": "未发现 CPU 持续高负载造成的性能瓶颈。",
        ".DS_Store prevention already enabled on network & USB volumes": "已禁止在网络和 USB 卷创建 .DS_Store",
        "Finder Cache Refresh": "访达缓存", "QuickLook thumbnails refreshed": "刷新快速查看缩略图",
        "Icon services cache rebuilt": "重建图标服务缓存", "App State Cleanup": "应用状态清理",
        "App saved states optimized": "已检查应用保存的状态", "Broken Config Repair": "配置修复",
        "All preference files valid": "所有偏好设置文件均有效", "Network Cache Refresh": "网络缓存",
        "DNS cache refresh skipped": "跳过 DNS 缓存刷新", "active VPN detected": "检测到 VPN 正在运行",
        "Database Optimization": "数据库优化", "No databases found to optimize": "没有需要优化的数据库",
        "Prevent Finder .DS_Store": "限制访达生成 .DS_Store", ".DS_Store prevention enabled on network & USB volumes": "已禁止在网络和 USB 卷创建 .DS_Store",
        "Legacy Overrides": "旧版覆盖设置", "No legacy App Nap or disk-image overrides found": "未发现旧版应用小憩或磁盘映像覆盖设置",
        "Network Stack Refresh": "刷新网络协议栈", "Network stack refresh skipped": "已跳过网络协议栈刷新",
        "Permission Repair": "权限修复", "User directory permissions already optimal": "用户目录权限正常",
        "Spotlight Optimization": "聚焦优化", "Spotlight index already optimal": "聚焦索引正常",
        "Spotlight Orphan Rules": "聚焦搜索规则", "Spotlight search rules already clean": "聚焦搜索规则正常",
        "Periodic Maintenance": "定期维护", "Periodic maintenance skipped": "已跳过定期维护",
        "not available on this macOS version": "当前 macOS 版本不支持", "Shared File Lists": "共享文件列表",
        "Shared file lists not readable": "无法读取共享文件列表", "check directory permissions and Full Disk Access": "请检查目录权限和完全磁盘访问权限",
        "Disk Health": "磁盘健康", "Disk verify skipped": "已跳过磁盘验证", "Login Items": "登录项",
        "Login items all healthy": "登录项均正常", "Quarantine Database Cleanup": "隔离数据库清理",
        "Quarantine database already clean": "隔离数据库无需清理", "Launch Agents Cleanup": "启动代理清理",
        "Launch Agents all healthy": "启动代理均正常", "Notifications": "通知",
        "Notification Center database is healthy": "通知中心数据库正常", "Usage Data": "使用数据",
        "Knowledge database is healthy": "使用记录数据库正常",
        "Desktop composition is busy. When another family is higher, treat this as a likely symptom rather than the root cause.": "桌面合成负载较高。如果其他类别负载更高，桌面合成繁忙可能只是伴随现象。"
    ]

    static func display(_ text: String) -> String {
        guard AppLanguage.current.isChinese else { return text }
        if let term = terms[text] { return term }
        guard !text.contains("/") else { return text }
        if text.hasPrefix("Likely bottleneck: ") {
            return text.replacingOccurrences(of: "Likely bottleneck: ", with: "可能的瓶颈：")
                .replacingOccurrences(of: "CPU sustained", with: "CPU 持续占用")
        }
        for (suffix, label) in [(" cache"," 缓存"), (" logs"," 日志"), (" old files"," 旧文件"), (" cleanup"," 清理")] where text.hasSuffix(suffix) {
            return String(text.dropLast(suffix.count)) + label
        }
        if let match = text.wholeMatch(of: #/(\d+) items? in (\d+) categor(?:y|ies)/#) {
            return "共 \(match.2) 类，\(match.1) 项"
        }
        if let match = text.wholeMatch(of: #/(\d+) unchanged \| (\d+) skipped \| (\d+) unavailable/#) {
            return "\(match.1) 项无变化 · \(match.2) 项已跳过 · \(match.3) 项不可用"
        }
        if let match = text.wholeMatch(of: #/(\d+) items?/#) { return "\(match.1) 项" }
        if let match = text.wholeMatch(of: #/(\d+) checked/#) { return "已检查 \(match.1) 项" }
        if text.hasPrefix("would free ") { return "预计释放 " + text.dropFirst(11) }
        return text
    }
}

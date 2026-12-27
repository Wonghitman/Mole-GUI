[English](README.md) · **简体中文**

<div align="center">

<img src="docs/icon.png" width="112" alt="Burrow 图标" />

# Burrow

**在 Mac 菜单栏看系统状态，在清理前看清要改动的内容。**

基于 [Mole](https://github.com/tw93/Mole) 的原生 SwiftUI 清理与监控工具，免费开源，支持 Apple 芯片和 macOS 26 及以上版本。

[![最新版本](https://img.shields.io/github/v/release/Wonghitman/Mole-GUI?color=16786c)](https://github.com/Wonghitman/Mole-GUI/releases/latest)
[![下载次数](https://img.shields.io/github/downloads/Wonghitman/Mole-GUI/total?color=236c99)](https://github.com/Wonghitman/Mole-GUI/releases)
[![许可证 GPL-3.0](https://img.shields.io/badge/license-GPL--3.0-2fa37a)](LICENSE)

**[下载 Burrow.dmg](https://github.com/Wonghitman/Mole-GUI/releases/latest/download/Burrow.dmg)** · [查看发布说明](https://github.com/Wonghitman/Mole-GUI/releases/latest) · [下载 SHA-256 校验清单](https://github.com/Wonghitman/Mole-GUI/releases/latest/download/SHA256SUMS.txt)

</div>

## 本分支的功能

这是 [khan-umirzakoff/Mole-GUI](https://github.com/khan-umirzakoff/Mole-GUI) 的社区分支，由 [Wonghitman](https://github.com/Wonghitman) 维护。Burrow 与 Mole 官方独立开发。

**v0.5.2 新增本地语言包**。打开「设置 → 语言」旁的「…」，即可导入自己的 JSON 翻译表，无需重新编译或修改已签名的应用。

<img src="docs/settings-zh.png" width="840" alt="设置页语言选择框旁的语言包管理菜单" />

### 制作和使用语言包

1. 在「…」菜单中选择「导出翻译模板…」，用文本编辑器打开 UTF-8 编码的 JSON 文件。将 `language` 改为显示名称，`locale` 改为语言代码，例如 `ja`、`fr-CA` 或 `zh-Hant`。
2. 保持左侧英文键名不变，填写右侧译文。保留每个编号占位符，可以调整顺序。支持只翻译部分条目，例如下面的日语示例。

```json
{
  "language": "日本語",
  "locale": "ja",
  "translations": {
    "Settings": "設定",
    "Language": "言語",
    "Upload {0}, download {1}": "下り {1}、上り {0}"
  }
}
```

3. 选择「导入语言包…」，选取不超过 1 MiB 的文件。导入后自动切换到该语言。修改后可以重新导入，相同语言代码会提示确认替换。语言包可以更改确认提示，请只导入可信来源的文件。
4. 可以通过「打开语言包目录」查看本地副本，或通过「移除语言包」删除副本。语言包存放在 `~/Library/Application Support/Burrow/Languages/`，升级应用后仍会保留。移除当前语言包后恢复跟随系统，其他目录中的原始文件不受影响。

默认**跟随系统**，读取 Mac 的首选语言。英语和简体中文使用内置翻译，其他语言优先匹配已安装的语言包，没有匹配时使用英文。手动选择的语言优先。缺失或空白的译文回退英文，未知键会被忽略，至少需要填写一个有效条目。Mole 原始输出和系统对话框可能保留原来的语言。

### 监控与维护

| 功能 | 怎么用 |
| --- | --- |
| 菜单栏监控 | CPU 使用率、内存使用率、上传和下载网速、CPU 温度、风扇转速共五个开关。关闭某项后自动收窄，全部关闭时只显示图标。 |
| 玻璃效果弹窗 | 点击菜单栏即可查看可用空间、健康度、实时负载、缓存、卸载残留和旧安装包。点击对应卡片进入详情页。 |
| 外观与启动 | 极简和点阵两种主题，可切换浅色、深色或跟随系统。支持登录时启动，以及在应用被删除后提示清理残留。 |
| 引擎管理 | 优先使用本机 Homebrew 安装的 Mole，缺失或关键文件不完整时回退到内置版。侧边栏和设置页显示当前来源及版本。 |
| 更新提醒 | 启动时在后台检查 Mole。有新版时右上角弹出提醒，菜单栏弹窗保留更新入口。Homebrew 版可在设置中一键升级。 |

**读数说明**　CPU 温度取可读传感器的平均值，风扇显示最高转速。设备没有风扇或读不到传感器时会显示「–」。健康度会等首个完整采样周期结束后再显示，通常约需 2 秒。可用空间采用 macOS 的容量估算，包含系统可回收的空间。

## 安装与校验

1. 从[本分支的发布页](https://github.com/Wonghitman/Mole-GUI/releases/latest)下载 `Burrow.dmg`。普通安装只需这个文件，想核对完整性可同时下载 `SHA256SUMS.txt`。
2. 在终端运行以下命令，确认输出为 `Burrow.dmg: OK`。如果校验失败，请停止安装，重新下载同一版本的两个文件。

   ```bash
   cd ~/Downloads
   grep '  Burrow.dmg$' SHA256SUMS.txt | shasum -a 256 -c -
   ```

3. 退出正在运行的 Burrow，打开磁盘映像，将 Burrow 拖入「应用程序」。上游版和本分支使用相同的应用名及标识，替换前可先备份旧版。
4. 本版采用临时签名，未经 Apple 公证。如果 macOS 阻止打开，请先确认下载来源和校验值，再到「系统设置 → 隐私与安全性」查看是否可以选择「仍要打开」。

从上游或早期本地构建切换到本分支时，请先手动安装一次本分支的 DMG，以切换到对应的更新通道。

## Burrow 和 Mole 如何更新

- **Burrow 应用**　从 v0.5.0 起，「Burrow → 检查 Burrow 更新…」使用本分支的 Sparkle 更新源。默认关闭自动检查和自动安装。发布页的 `Burrow.zip` 和 `appcast.xml` 供应用更新使用。
- **Homebrew 版 Mole**　在「设置 → 关于 Burrow」点击「检查 Mole 更新」。发现新版后点击「更新 Mole」，应用会运行 `brew upgrade --formula mole`，完成后重新读取版本。请先等待正在运行的扫描或清理结束。
- **内置 Mole**　无需预先安装 Homebrew。使用内置版时可以检查 Mole 上游版本，内置引擎随 Burrow 打包更新。

「设置 → 启动与后台 → 启动时检查 Mole 更新」默认开启。检查会根据当前引擎来源访问 Homebrew 或 GitHub 的版本接口，只有手动点击才会安装。关闭这个开关后仍可手动检查。

## 清理与维护

| 页面 | 可执行的操作 |
| --- | --- |
| 概览 | 查看磁盘、健康评分、CPU、内存、电池、网络和高负载进程。 |
| 清理 | 按类别预览缓存和日志，确认后运行 `mo clean`。 |
| 卸载 | 批量选择应用、预览关联文件，查找已删除应用遗留的缓存、日志和偏好设置。 |
| 优化 | 查看性能诊断和维护明细。若只剩访达缩略图、图标缓存刷新，会标为「仅有可选维护」，无需反复执行。 |
| 磁盘分析 | 通过矩形树图逐层查看目录，在访达中定位文件或将选中项目移到废纸篓。 |
| 开发项目 | 按项目查找构建产物，选择清理部分目录或交给 Mole 批量处理。 |
| 安装包 | 查找旧的 DMG、PKG、ISO 和 XIP 文件，按需移到废纸篓。 |
| 应用瘦身 | 查看通用应用中的 Intel 架构代码，选择要瘦身的应用。 |
| 操作记录 | 查看历史任务和变更记录。 |
| 设置 | 管理受保护路径、项目扫描目录、触控 ID 授权、外观、启动行为和菜单栏。 |

清理、卸载、优化、瘦身和批量清理构建目录由 Mole 执行，沿用其保护规则和权限检查。Burrow 直接处理的旧安装包、单个构建目录和磁盘分析中选定的文件会移到废纸篓。**执行前请核对预览，尤其是永久删除和应用瘦身。**

切换页面不会中断扫描。Burrow 会保留上次结果，在启动或重新激活时按需刷新缺失或超过 6 小时的结果。运行任务时可在窗口内查看进度、回答确认提示和打开日志。

## 快捷键

| 按键 | 操作 |
| --- | --- |
| ⌘1 至 ⌘9 | 按侧边栏顺序切换页面 |
| ⌘, | 打开设置 |
| ⌘R | 重新扫描，支持中止的页面可再次按下停止扫描 |
| ⌘F | 在卸载页搜索应用 |
| Esc | 取消选择或关闭当前提示 |
| Return | 确认当前高亮选项 |

## 本地数据与卸载

Burrow 将扫描缓存保存在 `~/Library/Caches/uz.khan.burrow`。Mole 使用 `~/.config/mole`、`~/.cache/mole` 和 `~/Library/Logs/mole` 保存配置、缓存和日志。

卸载时可先关闭登录启动，退出 Burrow，再将应用移到废纸篓。单独安装的 Homebrew 版 Mole 会保留。如果仍在终端使用 Mole，请保留其配置和日志。

## 从源码构建

在 Apple 芯片 Mac 上安装 Xcode 命令行工具。首次构建需要联网获取 Sparkle 依赖。

```bash
git clone https://github.com/Wonghitman/Mole-GUI.git
cd Mole-GUI
swift build
swift test
scripts/bundle.sh
scripts/dmg.sh
```

生成的应用和安装包分别位于 `build/Burrow.app` 和 `build/Burrow.dmg`。如果命令行工具找不到 Swift Testing 插件，可使用以下命令运行测试。

```bash
swift test -Xswiftc -plugin-path -Xswiftc /Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing
```

修改 `tr` 中的英文文案后，请运行 `python3 scripts/translation-keys.py` 刷新导出模板。

调试时可用 `swift run Burrow -startPage settings` 直接打开设置页。内置引擎位于 [Vendor/mole](Vendor/mole)，版本见 [VERSION](Vendor/mole/VERSION)。自行发布衍生版本时，请配置自己的更新源和签名密钥。

## 致谢与许可

感谢 [Burrow 原作者及贡献者](https://github.com/khan-umirzakoff/Mole-GUI)、[tw93 和 Mole 贡献者](https://github.com/tw93/Mole)。本项目沿用 [GPL-3.0](LICENSE) 许可。内置的 `analyze-go` 和 `status-go` 对应 [Mole V1.65.0 源码](https://github.com/tw93/Mole/tree/V1.65.0)。

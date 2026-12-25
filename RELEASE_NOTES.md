# Native IME Indicator v1.0.1

## v1.0.1

- 修复 Codex 等 Chromium / Electron 应用的系统级 `AXFocusedUIElement` 查询失败：现在优先按前台应用读取焦点控件，并保留系统级回退。
- 精确光标范围不可用或返回零矩形时，改用可编辑输入区域的 AX 边框定位指示球，避免仅开启光标模式时完全隐藏。
- 修复透明覆盖窗在副屏不显示的问题：改为每块屏幕独立透明面板，并用原生 `NSView.draw` 绘制圆点。
- 自动记住最近使用的本地输入源，应用重启后优先恢复该输入源。
- 新增针对输入区域回退位置的回归测试。

## v1.0.0

首个公开版本：用 Swift / AppKit 原生实现的 macOS 输入法与 Caps Lock 状态指示器。

## 功能

- 菜单栏实时显示当前输入语言与 Caps Lock 状态。
- 在文本光标或鼠标指针旁显示可配置颜色、大小和偏移的指示球。
- 为英语、中文、日语、韩语及任意自定义语言码设置颜色或隐藏状态。
- Caps Lock 开启时使用高优先级警示色。
- 进入可编辑文本框时自动切换到首选本地输入源或英文，离开后切回英文。
- 支持按应用名 / Bundle ID 的通配符允许与排除规则。
- 提供实时预览、输入源选择、运行中应用快速加入规则和登录时自动启动。
- 纯本机运行，无第三方依赖、网络请求、遥测或输入内容记录。

## 安装

1. 下载 `NativeIMEIndicator-arm64.zip` 并解压。
2. 将 `Native IME Indicator.app` 拖入 `/Applications`。
3. 从菜单栏打开应用，按提示到 **系统设置 → 隐私与安全性 → 辅助功能** 授权。
4. 将应用保留在稳定路径，避免重复授权。

系统要求：Apple Silicon（ARM64），macOS 13 或更高版本。

## 签名与验证

此版本采用 ad-hoc 临时签名，未使用 Developer ID 签名或 Apple 公证。首次打开时 macOS 可能显示安全提示。请核对来源与 `SHA256SUMS.txt`，或使用公开源码自行构建：

```sh
shasum -a 256 -c SHA256SUMS.txt
```

## 验证范围

发布前会执行无依赖核心测试、原生 ARM64 构建、`.app` 签名完整性校验、诊断模式输入源枚举与 ZIP 完整性校验。不同应用对 Accessibility 光标边界的支持程度不同，无法取得光标时会回退到鼠标旁；自动切换仅适用于 macOS 已启用且允许程序选择的输入源。

MIT License · https://github.com/Libra-Jiang/native-ime-indicator

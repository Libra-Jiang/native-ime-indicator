# Native IME Indicator

[下载最新版本](https://github.com/Libra-Jiang/native-ime-indicator/releases/latest) · [更新日志](RELEASE_NOTES.md)

一个原生 macOS 菜单栏输入法状态指示器：在文本光标或鼠标指针旁显示一个小色点，实时表示当前输入语言与 Caps Lock 状态。

本项目受 [HaujetZhao/IME-Indicator](https://github.com/HaujetZhao/IME-Indicator) 的功能启发，使用 Swift、AppKit 与 macOS 系统 API 独立实现，不含 Windows 专属代码，也不向其他进程注入动态库。

## 功能

- **输入状态提示**：按 ISO 639 语言码为中文、英语、日语、韩语及其他语言配置独立颜色；Caps Lock 开启时使用优先级更高的警示色。
- **光标跟随**：通过 Accessibility AX API 获取当前可编辑文本控件、选区锚点与字符屏幕范围，并在光标下方显示指示球；Codex / Chromium 等不返回字符矩形时，会定位到输入区域左侧。
- **鼠标跟随**：无法取得光标位置、光标关闭或焦点不在文本框时，可回退到鼠标指针旁显示。
- **自动切换**：进入可编辑文本框时切换到首选的中文 / 日文 / 韩文输入源或英文；离开文本框后切回英文。
- **按应用规则**：允许列表和排除列表支持 `*`、`?` 通配符，可填应用名或 Bundle ID，并可从运行中的应用快速添加。
- **输入源选择**：可指定本地语言输入源与英文输入源，也可自动选择。本机实测可识别搜狗拼音、ABC、系统日文与简体双拼等输入源。
- **原生设置界面**：实时预览颜色和大小，调整指示球直径及水平 / 垂直偏移，修改语言颜色、自动切换和应用规则。
- **菜单栏常驻**：快速启停、切换光标 / 鼠标模式、查看当前输入源与权限状态，并可设置登录时自动启动。
- **本地配置**：设置保存在 `~/Library/Application Support/Native IME Indicator/config.json`，改动即时生效。

## macOS 上的实现差异

参考项目面向 Windows。macOS 没有与 Win32 光标、插入符和输入法控制完全等价的公开接口，因此本项目采用系统公开 API 并明确处理能力边界：

| 能力 | macOS 实现 |
| --- | --- |
| 当前输入语言 | Carbon Text Input Sources API |
| Caps Lock | 系统会话修饰键状态 |
| 光标位置 | Accessibility 焦点控件、文本选区范围与 `AXBoundsForRange` |
| 鼠标位置 | 全局指针坐标轮询，不安装键盘或鼠标事件监听 |
| 自动切换 | `TISSelectInputSource` 选择已启用且可程序切换的输入源 |
| 其他应用兼容 | 无法取得 AX 光标时自动回退到鼠标旁；不注入目标进程，也不读取文本内容 |

macOS 不公开全局鼠标光标形状，因此这里不区分 I-Beam 等系统光标形态；启用鼠标跟随且未取得可用文本光标时，指示球会显示在鼠标旁。

## 系统要求

- Apple Silicon Mac（ARM64）
- macOS 13 或更高版本
- 辅助功能权限用于光标跟随和输入框焦点判断

鼠标旁指示、菜单栏当前输入源和 Caps Lock 状态不依赖辅助功能权限。

## 安装

1. 从 [Releases](https://github.com/Libra-Jiang/native-ime-indicator/releases/latest) 下载 `NativeIMEIndicator-arm64.zip` 并解压。
2. 将 `Native IME Indicator.app` 拖入 `/Applications`。
3. 首次打开后，在菜单栏图标中选择“辅助功能权限…”，到 **系统设置 → 隐私与安全性 → 辅助功能** 中允许 **Native IME Indicator**。
4. 将应用保留在稳定的 `/Applications` 路径，避免系统丢失授权记录。

发布包采用 ad-hoc 临时签名，尚未经过 Developer ID 签名与 Apple 公证。首次运行时 macOS 可能显示安全提示；可核对 `SHA256SUMS.txt` 后打开，或直接使用公开源码在本地构建。

```sh
shasum -a 256 -c SHA256SUMS.txt
```

## 使用

从菜单栏点击圆形图标可打开控制菜单：

- **启用指示器**：总开关。
- **在文本光标附近显示**：读取可编辑文本控件的光标位置。
- **在鼠标指针附近显示**：作为鼠标旁提示与 AX 回退位置。
- **自动切换输入法**：按焦点状态和应用规则切换输入源。
- **设置…**：打开“通用 / 外观 / 自动切换 / 关于”设置窗口。

### 自动切换规则

- “允许的应用”为空时不处理任何应用；`*` 表示全部应用。
- “排除的应用”优先于允许规则，例如排除 `com.apple.Terminal` 或 `Xcode`。
- 应用名匹配不区分大小写，例如 `Safari`、`com.apple.Safari`、`com.jetbrains.*`。
- 只有焦点从非文本框进入文本框、离开文本框或切换到另一个应用时才触发切换；在同一个文本框内手动切换输入法不会被反复改回。
- 目标输入源必须已在 macOS 中启用，并支持通过 `TISSelectInputSource` 被程序选择。

### 配置文件

图形设置会即时写入：

```text
~/Library/Application Support/Native IME Indicator/config.json
```

配置使用可读的 JSON，颜色采用 `#RRGGBBAA`。可将以下示例保存为 `config.json`，退出应用后编辑，再重新启动：

```json
{
  "isEnabled": true,
  "colors": {
    "en": { "color": "#0077ffeb", "isVisible": true },
    "zh": { "color": "#ff7800eb", "isVisible": true },
    "ja": { "color": "#e91e63eb", "isVisible": true },
    "ko": { "color": "#00c48ceb", "isVisible": true }
  },
  "capsLock": { "color": "#ff3b30f5", "isVisible": true },
  "autoSwitch": {
    "isEnabled": true,
    "enterNative": true,
    "match": ["*"],
    "exclude": ["com.apple.Terminal"]
  }
}
```

文件缺项时使用默认值；无法解析的配置文件会先复制为 `config.invalid-*.json`，再回退到默认配置。

## 诊断

不启动界面即可查看当前输入源、Caps Lock、辅助功能权限和可切换输入源：

```sh
"/Applications/Native IME Indicator.app/Contents/MacOS/NativeIMEIndicator" --diagnostics
```

也可通过命令行启用或停用登录项，便于自动化验证：

```sh
"/Applications/Native IME Indicator.app/Contents/MacOS/NativeIMEIndicator" --login-item enabled
"/Applications/Native IME Indicator.app/Contents/MacOS/NativeIMEIndicator" --login-item disabled
```

## 开发

项目使用 Swift Package Manager，无第三方依赖。

```sh
swift run CoreTests
swift build
./scripts/build-app.sh
bash scripts/package-release.sh
```

本机安装到 `/Applications`：

```sh
ditto "dist/Native IME Indicator.app" "/Applications/Native IME Indicator.app"
open "/Applications/Native IME Indicator.app"
```

`scripts/build-app.sh` 会运行核心测试、生成应用图标、组装 `.app`、进行 ad-hoc 签名并验证签名完整性。测试目标采用独立可执行套件，不依赖完整 Xcode 安装。

发布时推送与 `Resources/Info.plist` 一致的版本标签（例如 `v1.0.0`），或手动运行 **Release app** 工作流。工作流会重新测试和构建，上传 ARM64 ZIP 与 SHA-256 校验文件到 GitHub Releases。

## 隐私

- 不发起网络请求，不包含遥测、统计或自动更新下载器。
- 不安装键盘事件监听，不记录按键、输入文本、候选词、窗口标题或屏幕内容。
- Accessibility 读取仅用于可编辑控件角色、选区范围、字符边界框及焦点变化。
- 输入源列表、颜色和规则均保存在本机。

## 已知限制

- 光标位置和自动切换依赖目标应用正确实现 macOS Accessibility；部分 Electron / Chromium 应用、自绘控件、终端、游戏或安全输入框可能只提供焦点状态和输入区域边框，而不提供精确光标边界框。
- Codex 桌面端输入区是 `AXTextArea`，但当前 `AXBoundsForRange` / TextMarker 边界只返回零矩形；本项目会在输入区域左侧显示近似位置，不能伪装成精确光标坐标。
- 光标闪烁或选区变化时，`AXBoundsForRange` 的可用性由目标应用决定；无法取得有效矩形时会回退到鼠标旁。
- 部分第三方输入法的英文模式是输入法内部状态，而不是独立的系统输入源；自动切换只能选择 macOS 暴露且允许程序选择的输入源。
- 当前发布构建面向 Apple Silicon；Intel Mac 需另行添加 x86_64 构建与测试。
- 没有内置自动更新器；菜单中的“检查更新…”会打开 GitHub Releases 页面。

## 许可证

[MIT](LICENSE)

功能参考：[HaujetZhao/IME-Indicator](https://github.com/HaujetZhao/IME-Indicator)（MIT）。本仓库为独立 macOS 实现。

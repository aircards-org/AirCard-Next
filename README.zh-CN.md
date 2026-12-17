[English](README.md) | 简体中文

# AirCard Next

一款开源 iOS 应用，将 [AirCards 社区](https://aircards.org/) 与 Facet 的原生钱包卡面及系统自定义工具整合在一起。

**版本：** 0.2.1 · **Bundle ID：** `org.aircards.next` · **平台：** iOS 16.0+ · **许可证：** GPL-3.0

> **构建状态：** v0.2.0 已通过真机验证。v0.2.1 换上 AirCards 官方图标，并新增应用内语言切换（默认英文，在「关于 > Language」中切换）。

## 架构

AirCard Next 基于 SwiftUI 开发，由两个相互解耦的部分组成。

### 1. 社区

「社区」是第一个标签页，也是默认首页，使用标准的 `WKWebView` 加载 [https://aircards.org/](https://aircards.org/)。

- 不使用原生导航栏，网站自行管理页头和顶部安全区域。
- 登录及会话状态仅保存在 WebView Cookie 中。
- 原生应用不会读取或显示网站登录状态。
- 不提供原生账户，也没有 JavaScript 桥接。
- Stripe 结账页面及其他 HTTPS 页面均在 WebView 内打开。
- 通过 `window.open` 打开的弹窗以 Sheet 形式显示。

#### 卡面下载流程

1. 在社区网站下载卡面图片。
2. 应用拦截下载，将图片保存至应用沙盒内的 `Documents/CommunityDownloads` 目录。
3. 选择如何使用下载的图片：
   - **应用到钱包卡片：** 选择卡片后，图片会自动填入「钱包卡面」工具。
   - **保存到照片：** 将图片保存至系统照片图库。

下载目录最多保留 20 个文件，最长保留 14 天。

### 2. 工具、备份与关于

这三个标签页基于 huami1314 开发的 [Facet](https://github.com/huami1314/Facet) v0.2.3，将上游源码直接集成到项目中，仅做少量修改。

原生工具独立于社区网站及其登录会话运行。

## 功能

- 钱包卡面扫描、替换、备份与恢复
- 自定义应用图标
- AI 主屏幕整理
- 应用角标自定义
- 状态栏自定义
- 相机开关
- 系统调整
- 通话录音提示音自定义
- SpringBoard 刷新
- 会话日志
- 备份中心
- 控制中心小组件（iOS 18+）

## 环境要求

- iOS 16.0 或更高版本
- 控制中心小组件需要 iOS 18.0 或更高版本
- 从源码构建需要 Xcode 和 [XcodeGen](https://github.com/yonaskolb/XcodeGen)
- 安装时需要合适的签名或侧载方式

上游 Facet 标注的兼容范围为 iOS 16.0–27.3 RC。这是上游提供的兼容性信息，并非 AirCard Next 已验证的兼容范围。

无需越狱。根据签名方式的不同，首次配置侧载时可能需要使用一次电脑。

## 构建与安装

### 使用 XcodeGen 构建

Xcode 项目由 `project.yml` 生成。



安装 XcodeGen，生成项目并在 Xcode 中打开：

    brew install xcodegen
    xcodegen generate
    open AirCardNext.xcodeproj

在 Xcode 中选择 `AirCardNext` Scheme。

也可以通过命令行构建未签名的 Release 版本：

    xcodebuild build \
      -project AirCardNext.xcodeproj \
      -scheme AirCardNext \
      -configuration Release \
      -sdk iphoneos \
      CODE_SIGNING_ALLOWED=NO

## 持续集成（CI）

GitHub Actions 使用 `macos-15` 运行环境，在 iOS 模拟器上执行单元测试，并构建未签名的 Release IPA。

通过 Git 标签发布的版本包含以下附件：

- 未签名的 IPA
- 对应版本的源代码 tar 压缩包
- `sha256sums.txt`

## 安装

IPA **未签名**。请自行使用 AltStore、SideStore、Sideloadly 或 TrollStore 签名并安装。

部分重签名工具可能会改写 Bundle ID（`org.aircards.next`）或移除权限声明（entitlements），导致小组件（iOS 18+）和沙盒令牌辅助功能失效。

**关于**标签页提供了沙盒令牌（`blobswap`）辅助功能，适用于安装后的 App ID 与原始 App ID 不一致的情况。

- `AirCardNext.tipa.entitlements` 保留自上游 Facet，用于 TrollStore 打包。CI 不使用该文件。

## 测试

- `AirCardNextTests` 使用 XCTest 测试导航和下载策略。相关纯逻辑代码直接编译到测试包中。
- `Tests/StatusBarArchiveTests.swift` 是来自上游的独立测试，不属于 XCTest 测试目标。可在 macOS 上执行以下命令运行：

      scripts/test-status-bar.sh

## 本地化

- 英语（English）
- 简体中文
- 繁体中文（繁體中文）

## 许可证与上游项目

AirCardNext 采用 GNU 通用公共许可证第 3 版（GPL-3.0）授权。详见 [LICENSE](LICENSE)。

本项目基于 [huami1314](https://github.com/huami1314) 开发的 [Facet v0.2.3](https://github.com/huami1314/Facet)。

第三方声明请参阅 [NOTICE.md](NOTICE.md)。

## 已知限制

- **语言：** 应用默认英文，不跟随系统语言。可在「关于 > Language」切换英文、简体中文、繁體中文；社区标签页会以所选语言打开 aircards.org。小组件跟随系统语言。
- **Apple Pay：** `WKWebView` 中可能无法使用 Apple Pay。应用不注入任何脚本。Stripe 会回退到手动输入银行卡信息，部分 3DS 弹窗通过模态面板（Sheet）处理。
- **安全区域：** 网站页头必须通过 `viewport-fit=cover` 和 `env(safe-area-inset-top)` 适配顶部安全区域，否则可能被状态栏或灵动岛遮挡。
- **下载：** 下载需要附件响应、`download` 属性或 blob URL。应用不会拦截长按网页内嵌图片的操作。
- **小组件：** 小组件需要 iOS 18+ 和正确的签名，在 iOS 16–17 上不可用。
- **登录状态：** 网站会话仅依赖 Cookie。清除应用数据或重新安装应用会导致网站退出登录。

## 免责声明

修改系统文件属于非官方操作。**请先备份设备，并自行承担相关风险。**

部分更改可能需要强制退出应用、注销并重新加载系统界面（Respring）或重启设备后才能生效。

本软件依据 GPL-3.0 条款按原样提供，不附带任何担保。

<p align="center">
  <img src="docs/assets/logo.png" width="96" alt="AirCard Next 标志">
</p>

<h1 align="center">AirCard Next</h1>

<p align="center">在 iOS 16 – 27.3 上替换 Apple 钱包卡面。浏览社区、下载、应用、备份与还原，一个 App 全搞定。</p>

<p align="center">
  <a href="README.md">English</a> | 简体中文 | <a href="README.zh-TW.md">繁體中文</a> | <a href="README.ja.md">日本語</a> | <a href="README.ko.md">한국어</a> | <a href="README.de.md">Deutsch</a> | <a href="README.es.md">Español</a> | <a href="README.pt.md">Português</a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/iOS-16.0%E2%80%9327.3_RC-black?logo=apple&logoColor=white" alt="iOS 16.0-27.3 RC">
  <img src="https://img.shields.io/badge/version-0.2.4-green" alt="Version 0.2.4">
  <img src="https://img.shields.io/badge/license-GPL--3.0-orange" alt="License GPL-3.0">
</p>

<p align="center">
  🌐 <a href="https://aircards.org/">aircards.org</a> · 💬 <a href="https://discord.gg/tUfT4CRJmH">Discord</a> · 📖 <a href="https://aircards.org/zh-CN/guide/">安装指南</a>
</p>

## 兼容性

AirCard Next 需要 iOS 16.0 或更高版本，控制中心小组件需要 iOS 18.0 或更高版本。无需越狱。

## 功能

- **内置社区** — 在「社区」标签页浏览 [aircards.org](https://aircards.org/)，下载卡面后可直接应用到钱包卡片或保存到相册，无需离开应用。
- **扫卡替换** — 扫描 Apple 钱包中的卡片并替换卡面；替换改变的是本机显示的卡面图片。
- **自动备份，一键还原** — 每次替换前自动备份原始卡面，在「备份」标签页一键即可还原。
- **免重启刷新** — 新卡面尚未显示时，可在「关于」页刷新 SpringBoard；同一页面还提供会话日志，方便排查问题。
- **控制中心小组件** — 在 iOS 18 及更高版本上添加控制中心小组件。
- **三语界面** — 内置英文、简体中文与繁體中文，默认英文，可在「关于」页切换。
- **账号只留在 WebView** — 「社区」标签页的登录状态保存在 WebView Cookie 中，原生界面不会读取或显示网站登录状态，也没有原生账号系统。

## 界面截图

<p align="center">
  <img src="docs/screenshots/community.jpg" alt="社区" width="22%">
  <img src="docs/screenshots/wallet.jpg" alt="钱包" width="22%">
  <img src="docs/screenshots/backups.jpg" alt="备份" width="22%">
  <img src="docs/screenshots/about.jpg" alt="关于" width="22%">
</p>

## 安装

IPA 未签名，需要先签名才能运行。

1. 从 [GitHub 最新 Release](https://github.com/aircards-org/aircard-next/releases/latest) 下载 AirCard Next 的 IPA（备用：aircards.org 的[安装指南](https://aircards.org/zh-CN/guide/#install)）。
2. 用下面两种方式之一签名安装。
3. 如 iOS 提示，在设置中信任开发者证书并开启开发者模式，按提示重启。
4. 打开 AirCard Next，越过欢迎页即可使用。[安装指南](https://aircards.org/zh-CN/guide/)有每一步的详细说明。

**方式一：Xcode 自签**

在 Xcode 登录你的 Apple ID，连接 iPhone，在 Window → Devices and Simulators 中选中你的 iPhone，在 Installed Apps 处添加 IPA 签名安装。

**方式二：侧载工具**

使用 [SideStore](https://sidestore.io/)、[AltStore](https://altstore.io/) 或 [Sideloadly](https://sideloadly.io/) 侧载 IPA。根据所选方式的不同，首次配置侧载可能需要使用一次电脑。

也可以添加官方 AltStore/SideStore 源，一键安装和更新 AirCard Next，无需手动下载 IPA：

```
https://raw.githubusercontent.com/aircards-org/aircard-next/main/apps.json
```

- AltStore: `altstore://source?url=https://raw.githubusercontent.com/aircards-org/aircard-next/main/apps.json`
- SideStore: `sidestore://source?url=https://raw.githubusercontent.com/aircards-org/aircard-next/main/apps.json`

> 使用免费 Apple ID 时，侧载应用 7 天后过期，且同时最多只能有 3 个侧载应用处于可用状态。请在过期前刷新签名，不要删除应用。

## 使用方法

1. 在**「社区」**标签页的 aircards.org 上挑选喜欢的卡面。
2. 下载后选择 **Apply（应用）**，也可以改为保存到相册。
3. 选择要更换的钱包卡片并确认替换。写入前会自动备份原始卡面。
4. 如果新卡面尚未在钱包中显示，在「关于」页使用**刷新 SpringBoard**，然后重新打开钱包。
5. 如需撤销更改，打开**「备份」**标签页，一键还原原始卡面。

也可以从**「钱包」**标签页开始，扫描卡片并用相册中的图片替换卡面。

## 社区

- 🌐 [aircards.org](https://aircards.org/) — 浏览、下载卡面，也可以分享自己的设计。
- 💬 [Discord](https://discord.gg/tUfT4CRJmH) — 提问求助、交流使用心得、跟进应用更新。

## 从源码构建

从源码构建需要 Xcode 和 [XcodeGen](https://github.com/yonaskolb/XcodeGen)。Xcode 项目由 `project.yml` 生成：

```bash
brew install xcodegen
xcodegen generate
open AirCardNext.xcodeproj
```

在 Xcode 中选择 `AirCardNext` Scheme。也可以通过命令行构建未签名的 Release 版本：

```bash
xcodebuild build \
  -project AirCardNext.xcodeproj \
  -scheme AirCardNext \
  -configuration Release \
  -sdk iphoneos \
  CODE_SIGNING_ALLOWED=NO
```

应用结构见 [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)，CI、测试与签名说明见 [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md)（均为英文）。

## 已知限制

- **系统更新** — iOS 更新可能使卡面替换失效，直到底层方法跟进。建议更新系统前先还原原始卡面。
- **Apple 同步** — 钱包同步或重新添加卡片可能把已替换的卡面覆盖回银行设计，之后需要重新应用卡面。
- **免费 Apple ID** — 侧载签名 7 天后过期，同时最多 3 个侧载应用可用。
- **WebView 中的 Apple Pay** — 「社区」标签页的 WebView 中可能无法使用 Apple Pay，结账时会回退到手动输入银行卡信息。
- **小组件** — 控制中心小组件需要 iOS 18 或更高版本及正确的签名，iOS 16–17 上不可用。
- **登录 Cookie** — 社区登录状态保存在 WebView Cookie 中，清除应用数据或重新安装应用会导致网站退出登录。

## 致谢

AirCard Next 的钱包、备份与关于功能基于 huami1314 开发的 Facet v0.2.3，在 GPL-3.0 下使用，仅做少量修改。卡面替换依赖社区发现的 hotd0g 方法。感谢各位。

Facet：[github.com/huami1314/Facet](https://github.com/huami1314/Facet) · 第三方声明全文：[NOTICE.md](NOTICE.md)

## 许可证

AirCard Next 采用 GNU 通用公共许可证第 3 版（GPL-3.0）授权。许可证全文见 [LICENSE](LICENSE)，第三方声明见 [NOTICE.md](NOTICE.md)。

## 免责声明

AirCard Next 与 Apple 无关联。AirCard Next 与 Mak5er 早期的 AirCard 应用无关联。

AirCard Next 改变的是本机显示的卡面，不改变你的卡片账户，也不影响支付方式。修改系统文件存在风险：**请先备份设备，并自行承担相关风险。**部分更改可能需要强制退出应用、注销并重新加载系统界面（Respring）或重启设备后才能生效。

本软件依据 GPL-3.0 条款按原样提供，不附带任何担保。

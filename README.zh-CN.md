# AirCard Next

[English](README.md) | [简体中文](README.zh-CN.md)

*正式发布时将提供更多语言版本。*

![License: GPL-3.0](https://img.shields.io/badge/license-GPL--3.0-blue.svg)
![Platform: iOS 16.0+](https://img.shields.io/badge/platform-iOS%2016.0%2B-lightgrey.svg)
![Status: alpha](https://img.shields.io/badge/status-alpha-orange.svg)

AirCard Next 是 [aircards.org](https://aircards.org) 商城的 iOS 配套 App。你可以在 App 里浏览、购买 Apple Wallet 卡面图，再把买到的卡面应用到这台 iPhone 上 Apple Wallet 里的卡片。应用前会自动备份原卡面，之后随时可以还原。核心体验就是 **逛 → 买 → 换**，一条流程走完。

> [!IMPORTANT]
> **这是 Alpha 版本（v0.1.0）。** 当前版本**尚未在真机上完整验证**。开发环境是 Linux，CI 只保证能编译、单元测试能通过。使用中可能遇到各种问题，安装前请先阅读[已知限制](#已知限制)。

> [!WARNING]
> **应用卡面会修改设备上的系统文件。** 修改系统文件存在风险。AirCard Next 每次应用前都会自动备份，并支持一键还原；第一份（原始）备份不可删除。请自行承担使用风险。

## 功能

- **App 内商城**：用 WebView 承载 aircards.org 商城，登录状态在重启后依然保留。浏览、登录、购买、已购内容都直接复用网站。
- **独立的结账页**：Stripe Checkout 在单独的 Sheet 中打开，不注入任何脚本。结账完成跳回 aircards.org 后，App 会识别到这笔购买，并弹出原生横幅，引导你去应用卡面。
- **下载接管**：在网页上下载已购商品时，App 会接管下载，提供三个操作：**应用到钱包**、**存入相册**、**分享**。
- **我的卡面（原生）**：列出钱包里的卡片，并以网格形式展示已购卡面。
- **一键应用流程**：步骤依次为：
  1. 选择钱包卡片；
  2. 裁剪为 1536×969；
  3. 确认；
  4. App 自动备份当前卡面；
  5. App 写入新卡面；
  6. App 刷新。
- **备份与还原**：每次应用前都会先备份，支持一键还原。原始备份受保护，不可删除。
- **工具**：Facet 风格系统定制工具集的入口。目前哪些可用，见[工具状态](#工具状态)。
- **设置与关于**：包含许可页、Facet 署名，以及获取源码的说明。

### 工具状态

| 工具 | v0.1 状态 |
|---|---|
| 主屏幕（SpringBoard）刷新 | ✅ 可用 |
| App 内日志查看 | ✅ 可用 |
| 应用图标 | 🚧 已有入口，暂不可用 |
| 角标 | 🚧 已有入口，暂不可用 |
| 状态栏 | 🚧 已有入口，暂不可用 |
| 相机选项 | 🚧 已有入口，暂不可用 |
| 系统选项 | 🚧 已有入口，暂不可用 |
| 通话提示音 | 🚧 已有入口，暂不可用 |
| 快捷指令 / 小组件 | 🚧 已有入口，暂不可用 |

标记为 🚧 的入口目前只是占位，将在后续版本中完善。

## 截图

完成真机验证后会补充截图。

| 商城 | 我的卡面 | 应用流程 | 工具 | 设置 |
|---|---|---|---|---|
| *敬请期待* | *敬请期待* | *敬请期待* | *敬请期待* | *敬请期待* |

## 工作原理

AirCard Next 是一个包裹 WKWebView 的原生 SwiftUI 壳。原生侧只负责网站做不了的事：替换钱包卡面、备份与还原、工具集。

### 四个 Tab

| Tab | 实现方式 |
|---|---|
| 商城 | WKWebView 承载 aircards.org，使用持久化的网站数据存储 |
| 我的卡面 | 原生：钱包卡片 + 已购卡面网格 |
| 工具 | 原生 |
| 设置 | 原生 |

### 进入应用流程的入口

共有三个入口，最终都进入同一个原生 `ApplyFlow`，而且都不需要网站做任何改动：

1. **原生已购网格**，数据来自 `/api/commerce/me`；
2. **导航栏上的原生「应用」按钮**，当前页面是已购商品时显示；
3. **网页下载接管**，作用于已购商品。

### JS Bridge

网页可以通过 `window.AirCard.call(method, params)` 调用 App，例如：

```js
window.AirCard.call('card.applyFromProduct', { productId: '...' })
```

Bridge 支持五个方法：`app.getInfo`、`card.applyFromProduct`、`nav.open`、`auth.changed`、`ui.haptic`。

- **谁可以调用**：只有通过 **https** 加载、来自 **aircards.org** 域名的**主 frame**。其他来源的调用一律返回 `FORBIDDEN_ORIGIN`。
- **传递什么**：Bridge 只传 `productId`。原生侧先同步 WebView 的 Cookie，再自行调用下载接口。这样鉴权留在服务端，大图也不经过 JavaScript。
- **兜底方式**：下载接口返回 `401` 时，改用页面上下文中的 fetch 兜底。

Bridge 属于增强路径。即使网站没有针对 Bridge 做任何适配，完整流程也能走通。

### 卡面写入

v0.1 的卡面写入是本项目自己的实现，不包含任何 Facet 源码。

- **无沙盒环境（如 TrollStore）**：直接读写卡面文件。
- **普通侧载签名**：Facet 在这种情况下使用的系统文件访问授权通道（hotd0g 机制）**尚未移植**。运行时会先做能力探测；探测结果为不可用时，App 会明确告知，并改为提供保存图片的选项。

## 从源码构建

环境要求：

- macOS
- Xcode 16
- [XcodeGen](https://github.com/yonaskolb/XcodeGen)

构建步骤：

```sh
brew install xcodegen
xcodegen generate
open AirCardNext.xcodeproj
```

项目信息：

- 最低系统版本：iOS 16.0（iPhone）
- Bundle ID：`org.aircards.AirCardNext`
- 版本：0.1.0

CI 运行在 GitHub Actions 的 macOS 环境上。每次 push 都会构建未签名 IPA 并运行单元测试。推送 `v*` 标签会发布 Release，附带 IPA、源码包和 SHA-256 校验值。

## 安装（侧载）

AirCard Next **不在 App Store 上架**，只以**未签名 IPA** 的形式分发，需要你自己签名。

1. 从本项目的 Releases 页面下载 IPA。
2. （可选）用发布的 SHA-256 校验值核对文件。
3. 使用 **SideStore**、**AltStore**、**LiveContainer** 或 **TrollStore** 等侧载工具签名并安装。
4. 自签时，Bundle ID 必须与描述文件（provisioning profile）中的 App ID 一致，或者改用通配符描述文件。

注意事项：

- **证书吊销**：签名证书可能会被吊销。吊销后 App 将无法启动，需要重新签名并安装。
- **哪种安装方式能写入卡面**：普通侧载签名下，v0.1 暂时无法写入卡面（见[已知限制](#已知限制)）。TrollStore 等无沙盒安装方式走直接读写路径。

## 与 Aircards 网站的关系

AirCard Next 是 aircards.org 商城的配套 App。

- **网站负责**：账户、商品目录、结账、已购内容。
- **App 补充**：原生的钱包卡面应用、备份与还原，以及工具集。

支付统一走网站的 Stripe Checkout。App 没有 App 内购买，也不包含任何支付密钥或 API 密钥。

## 与 Facet 的关系及署名

AirCard Next 受开源项目 **[Facet](https://github.com/huami1314/Facet)**（作者 **huamidev**，GPL-3.0 许可）启发，并围绕其设计。Facet 提供：

- **钱包卡片管理**：扫描、裁剪、应用、备份/还原；
- **系统定制工具集**：应用图标、角标、状态栏、相机选项、系统选项、通话提示音、快捷指令/小组件、主屏幕刷新、日志。

AirCard Next 是一套独立的代码库，在这一设计基础上新增了：

- aircards.org 商城 WebView 壳；
- JS Bridge；
- 原生已购卡面网格与一键应用；
- CI/Release 流水线。

**v0.1 不包含任何 Facet 源码。** 如果将来引入（vendor）Facet 代码：

- 会保留 Facet 原有的版权头；
- 会在 [NOTICE.md](NOTICE.md) 中注明所做的修改。

Facet 致谢了以下上游项目，我们在此一并致谢：

- **hotd0g**：lostfnm（Simon Münch），GPL-3.0
- **blobswap**：YangJiiii / rooootdev
- **NeoSpring**：rooootdev，GPL-3.0
- **AirBeep**：LinkPass888
- **Nugget**：leminlimez

详情见 [NOTICE.md](NOTICE.md)。

## 隐私与安全

- **卡面处理全部在本地完成**：裁剪、备份、写入都在设备上进行。
- **App 内不含密钥**：安装包中没有任何 secret 或 API key。
- **支付在网站完成**：通过 aircards.org 的 Stripe Checkout 进行，不经过 App。
- **Bridge 受限**：只有通过 https 加载的 aircards.org 主 frame 才能调用，其他来源一律收到 `FORBIDDEN_ORIGIN`。
- **鉴权留在服务端**：Bridge 只传商品 ID，App 借助 WebView 的会话 Cookie 在原生侧下载图片。
- **系统文件风险有保护措施**：修改系统文件存在风险。App 应用前自动备份，原始备份永久保留，并支持一键还原。

## 已知限制

- **尚未真机验证**：开发环境是 Linux，CI 只保证编译通过和单元测试通过。除此之外的环节都还没在真机上测过：侧载安装、登录、购买、更换卡面整条链路仍需真机冒烟测试。
- **普通侧载签名下暂时无法写入卡面**：系统文件授权通道（Facet 的 hotd0g 机制）尚未移植。
  - 能力探测结果为不可用时，App 会明确提示，并降级为保存图片。
  - v0.2 有两个备选方案：以 GPL 合规方式引入 Facet 代码，或者自研通道。目前尚未决定。
- **Apple Pay 大概率不可用**：侧载 WebView 中很可能用不了 Apple Pay，结账以银行卡支付为主。
- **邮件 OTP 链接无法登录 App**：在系统浏览器中打开 OTP 邮件链接，登录状态不会带进 App。v0.1 请改为手动输入验证码。
- **大部分工具只是占位**：只有主屏幕刷新和日志查看可用，其他工具入口暂不可用。
- **App 界面目前只有中文**：文档提供中英文版本，但 App 界面的英文本地化计划在后续版本加入。
- **仅支持 iPhone 竖屏。**

## 路线图

- [最快上线规划（v0.1）](docs/fastest-launch-plan.md)：当前版本的范围、限制、上线步骤和验收标准。
- [长期规划](docs/long-term-roadmap.md)：原生化路线、卡面写入通道决策、网站接口演进、上架可行性与风险。

计划要点：

| 版本 | 计划内容 |
|---|---|
| v0.2 | 补齐卡面写入通道；工具页全部可用；已购内容离线缓存；App 内更新提示；英文本地化；卡面更换历史 |
| v0.3 | 原生商品列表与详情页；在钱包卡片上实时预览卡面 |
| v0.4 | 原生登录；通过 `aircard://` 从结账页跳回 App |
| v1.0 | 商城完全原生化 |

以上均为计划，不构成承诺。

## 参与贡献

欢迎提交 Issue 和 Pull Request。详细的贡献指南将在之后发布。

## 许可证

AirCard Next 采用 **GNU 通用公共许可证 v3.0（GPL-3.0）** 授权，详见 [LICENSE](LICENSE)。

署名、致谢和源码获取说明见 [NOTICE.md](NOTICE.md)。每个 Release 除 IPA 外都附带对应的源码包。


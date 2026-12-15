# AirCard Next

iOS App：Aircards.org 卡面商城 + Apple Wallet 卡面替换，融合开源项目 [Facet](https://github.com/huami1314/Facet) 的系统自定义工具集。

核心闭环：App 内逛商城买卡面 → 一键应用到本机钱包卡（自动备份、可还原）。

## 形态（v0.1 最快版）

- **商城**：WKWebView 承载 aircards.org（浏览/登录/购买/已购复用网站），Stripe Checkout 独立 Sheet，购买回跳后原生横幅引导应用。
- **我的卡面**：原生钱包卡列表 + 已购卡面网格，ApplyFlow（选卡 → 裁剪 1536×969 → 确认 → 备份→写入→刷新）。
- **工具**：Facet 工具集入口（主屏幕刷新、日志可用；应用图标/角标/状态栏/相机等后续版本完善）。
- **Bridge**：`window.AirCard.call('card.applyFromProduct', {productId})`，仅 aircards.org 主 frame 可调用；闭环不依赖网站前端改造（已购网格/导航栏按钮/下载拦截三入口）。

规划文档：[最快上线规划](docs/最快上线规划.md) · [长期规划](docs/长期规划.md)

## 构建

需要 macOS + Xcode 16 + [XcodeGen](https://github.com/yonaskolb/XcodeGen)：

```bash
brew install xcodegen
xcodegen generate
open AirCardNext.xcodeproj
```

CI（GitHub Actions macOS）每次 push 构建未签名 IPA 并跑单测；打 `v*` tag 触发 Release（IPA + 源码包 + sha256）。

## 安装

侧载分发（不上 App Store）：用 SideStore / AltStore / LiveContainer / TrollStore 安装 Release 中的 IPA。自签名时 Bundle ID 须与描述文件 App ID 一致（或用通配描述文件）。签名证书可能被吊销，届时需重签。

## 已知限制

- 未真机全链路验证（开发机 Linux，CI 只保证编译与单测）。
- 卡面写入：无沙盒环境（TrollStore 等）直读直写；普通侧载签名下的系统文件访问授权通道尚未移植，不可用时 App 明确提示并降级为保存图片。见长期规划 v0.2 决策。
- 购买走 Stripe 网页结账（侧载分发不用 IAP）；Apple Pay 在侧载 WebView 中大概率不可用。

## 许可证

GPL-3.0，见 [LICENSE](LICENSE)。基于 Facet（作者 huamidev，GPL-3.0）的功能与设计，署名与修改说明见 [NOTICE.md](NOTICE.md)。分发 IPA 时须同时提供对应源码——每个 Release 附源码包。

修改系统文件存在风险，请先备份；App 应用卡面前会自动备份并支持一键还原。

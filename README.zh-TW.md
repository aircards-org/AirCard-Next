<p align="center">
  <img src="docs/assets/logo.png" width="96" alt="AirCard Next logo">
</p>

<h1 align="center">AirCard Next</h1>

<p align="center">在 iOS 16 – 27.3 上更換 Apple Wallet 卡面。瀏覽社群、下載、套用、備份與還原，一個 App 全搞定。</p>

<p align="center">
  <a href="README.md">English</a> | <a href="README.zh-CN.md">简体中文</a> | 繁體中文 | <a href="README.ja.md">日本語</a> | <a href="README.ko.md">한국어</a> | <a href="README.de.md">Deutsch</a> | <a href="README.es.md">Español</a> | <a href="README.pt.md">Português</a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/iOS-16.0%E2%80%9327.3_RC-black?logo=apple&logoColor=white" alt="iOS 16.0-27.3 RC">
  <img src="https://img.shields.io/badge/version-0.2.4-green" alt="Version 0.2.4">
  <img src="https://img.shields.io/badge/license-GPL--3.0-orange" alt="License GPL-3.0">
</p>

<p align="center">
  🌐 <a href="https://aircards.org/">aircards.org</a> · 💬 <a href="https://discord.gg/tUfT4CRJmH">Discord</a> · 📖 <a href="https://aircards.org/zh-TW/guide/">安裝指南</a>
</p>

## 相容性

AirCard Next 需要 iOS 16.0 或更新版本，控制中心小工具需要 iOS 18.0 或更新版本。無需越獄。

## 功能

- **內建社群** — 在「社群」分頁直接瀏覽 [aircards.org](https://aircards.org/)，下載卡面後即可套用到 Wallet 卡片或儲存到「照片」，全程不需離開 App。
- **掃描並更換** — 掃描 Apple Wallet 中的卡片並更換卡面；更換的是裝置上顯示的卡片圖片。
- **自動備份，一鍵還原** — 每次更換前都會先備份原始卡面，之後可在「備份」分頁一鍵還原。
- **免重開機重新整理** — 新卡面尚未顯示時，可在「關於」分頁重新整理 SpringBoard；同一處也提供工作階段紀錄，方便排查問題。
- **控制中心小工具** — 在 iOS 18 或更新版本上加入控制中心小工具。
- **三種語言** — 內建英文、簡體中文與繁體中文，預設為英文，可在「關於」中切換。
- **帳號只留在 WebView** — 「社群」分頁的登入狀態保存在 WebView cookies 中，原生畫面不會讀取或顯示你的網站登入狀態，也沒有原生帳號系統。

## 介面截圖

<p align="center">
  <img src="docs/screenshots/community.jpg" alt="社群" width="22%">
  <img src="docs/screenshots/wallet.jpg" alt="錢包" width="22%">
  <img src="docs/screenshots/backups.jpg" alt="備份" width="22%">
  <img src="docs/screenshots/about.jpg" alt="關於" width="22%">
</p>

## 安裝

IPA 未經簽名，必須先簽名才能執行。

1. 從[最新 GitHub Release](https://github.com/aircards-org/aircard-next/releases/latest) 下載 AirCard Next IPA（鏡像：aircards.org 上的[安裝指南](https://aircards.org/zh-TW/guide/#install)）。
2. 用以下兩種方式之一簽名並安裝。
3. 如果 iOS 提示，請在「設定」中信任開發者憑證並開啟「開發者模式」，再依提示重新啟動裝置。
4. 開啟 AirCard Next，通過歡迎畫面繼續。詳細步驟請見[安裝指南](https://aircards.org/zh-TW/guide/)。

**方式一：用 Xcode 自行簽名**

在 Xcode 登入你的 Apple ID，連接 iPhone，然後從 Window → Devices and Simulators 簽名並安裝 IPA：選取你的 iPhone，在 Installed Apps 下加入 IPA。

**方式二：側載工具**

用 [SideStore](https://sidestore.io/)、[AltStore](https://altstore.io/) 或 [Sideloadly](https://sideloadly.io/) 側載 IPA。依所選方式不同，首次設定側載可能需要用一次電腦。

也可以加入官方 AltStore/SideStore 來源，一鍵安裝和更新 AirCard Next，無需手動下載 IPA：

```
https://raw.githubusercontent.com/aircards-org/aircard-next/main/apps.json
```

- AltStore: `altstore://source?url=https://raw.githubusercontent.com/aircards-org/aircard-next/main/apps.json`
- SideStore: `sidestore://source?url=https://raw.githubusercontent.com/aircards-org/aircard-next/main/apps.json`

> 使用免費 Apple ID 時，側載 App 會在 7 天後到期，且同時最多只能啟用 3 個側載 App。請在到期前重新整理簽名，不要刪除 App。

## 使用方式

1. 在**社群**分頁，於 aircards.org 挑選喜歡的卡面。
2. 下載後選擇**套用**，或改為儲存到「照片」。
3. 選取要更換的 Wallet 卡片並確認。寫入前會自動備份原始卡面。
4. 如果新卡面尚未出現在 Wallet 中，請在「關於」分頁使用**重新整理 SpringBoard**，再重新開啟 Wallet。
5. 若要復原變更，開啟**備份**分頁，一鍵還原原始卡面。

你也可以從 **Wallet** 分頁開始，掃描卡片後用「照片」中的圖片更換卡面。

## 社群

- 🌐 [aircards.org](https://aircards.org/) — 瀏覽與下載卡面，也分享你自己的設計。
- 💬 [Discord](https://discord.gg/tUfT4CRJmH) — 提問、取得協助並追蹤 App 更新。

## 從原始碼建置

從原始碼建置需要 Xcode 與 [XcodeGen](https://github.com/yonaskolb/XcodeGen)。Xcode 專案由 `project.yml` 產生：

```bash
brew install xcodegen
xcodegen generate
open AirCardNext.xcodeproj
```

在 Xcode 中選取 `AirCardNext` scheme。或者，從命令列建置未簽名的 Release 設定：

```bash
xcodebuild build \
  -project AirCardNext.xcodeproj \
  -scheme AirCardNext \
  -configuration Release \
  -sdk iphoneos \
  CODE_SIGNING_ALLOWED=NO
```

App 的組成方式請見 [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)，CI、測試與簽名說明請見 [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md)。

## 已知限制

- **iOS 更新** — 系統更新可能讓卡面更換失效，直到底層方法跟上為止。建議在更新 iOS 前先還原原始卡面。
- **Apple 同步** — Wallet 同步或重新加入卡片，可能會把已更換的卡面覆寫回銀行設計；事後重新套用即可。
- **免費 Apple ID** — 側載簽名 7 天後到期，同時最多只能啟用 3 個側載 App。
- **WebView 中的 Apple Pay** — 「社群」分頁的 WebView 內可能無法使用 Apple Pay，結帳時需改為手動輸入卡片。
- **小工具** — 控制中心小工具需要 iOS 18 或更新版本且簽名正確；在 iOS 16–17 上無法使用。
- **登入 cookies** — 社群登入保存在 WebView cookies 中，清除 App 資料或重新安裝 App 會登出網站帳號。

## 致謝

AirCard Next 的 Wallet、備份與「關於」功能以 huami1314 的 Facet v0.2.3 為基礎，依 GPL-3.0 使用並做了最小修改。卡面更換仰賴社群發現的 hotd0g 方法。謝謝你們。

Facet：[github.com/huami1314/Facet](https://github.com/huami1314/Facet) · 完整第三方聲明：[NOTICE.md](NOTICE.md)

## 授權

AirCard Next 依 GNU General Public License v3.0（GPL-3.0）授權。授權全文請見 [LICENSE](LICENSE)，第三方聲明請見 [NOTICE.md](NOTICE.md)。

## 免責聲明

AirCard Next 與 Apple 無關。AirCard Next 也與 Mak5er 先前的 AirCard App 無關。

AirCard Next 更換的是裝置上顯示的卡面，不會改變你的卡片帳戶或付款方式。修改系統檔案存在風險：**請先備份裝置，並自行承擔風險。**部分變更可能需要強制關閉 App、重新啟動 SpringBoard（respring）或重新啟動裝置。

本軟體依 GPL-3.0 條款按現況提供，不附任何擔保。

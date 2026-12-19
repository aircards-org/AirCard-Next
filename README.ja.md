<p align="center">
  <img src="docs/assets/logo.png" width="96" alt="AirCard Next logo">
</p>

<h1 align="center">AirCard Next</h1>

<p align="center">iOS 16 – 27.3 で Apple Wallet のカードデザインを変更。コミュニティの閲覧、ダウンロード、適用、バックアップ、復元まで、すべて1つのアプリで。</p>

<p align="center">
  <a href="README.md">English</a> | <a href="README.zh-CN.md">简体中文</a> | <a href="README.zh-TW.md">繁體中文</a> | 日本語 | <a href="README.ko.md">한국어</a> | <a href="README.de.md">Deutsch</a> | <a href="README.es.md">Español</a> | <a href="README.pt.md">Português</a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/iOS-16.0%E2%80%9327.3_RC-black?logo=apple&logoColor=white" alt="iOS 16.0-27.3 RC">
  <img src="https://img.shields.io/badge/version-0.2.4-green" alt="Version 0.2.4">
  <img src="https://img.shields.io/badge/license-GPL--3.0-orange" alt="License GPL-3.0">
</p>

<p align="center">
  🌐 <a href="https://aircards.org/">aircards.org</a> · 💬 <a href="https://discord.gg/tUfT4CRJmH">Discord</a> · 📖 <a href="https://aircards.org/ja/guide/">インストールガイド</a>
</p>

## 対応環境

AirCard Next には iOS 16.0 以降が必要です。コントロールセンターウィジェットには iOS 18.0 以降が必要です。脱獄は不要です。

## 機能

- **コミュニティ内蔵** — 「コミュニティ」タブで [aircards.org](https://aircards.org/) を閲覧し、カードデザインをダウンロードして、アプリを離れることなく Wallet のカードに適用したり「写真」に保存したりできます。
- **スキャンして変更** — Apple Wallet 内のカードをスキャンしてデザインを変更します。変わるのはデバイスに表示されるカード画像です。
- **自動バックアップ、ワンタップ復元** — 変更前に元のデザインが自動でバックアップされ、「バックアップ」タブからワンタップで復元できます。
- **再起動なしで更新** — 新しいデザインがまだ表示されないときは、「情報」タブから SpringBoard を更新できます。トラブルシューティング用のセッションログも同じ場所にあります。
- **コントロールセンターウィジェット** — iOS 18 以降でコントロールセンターウィジェットを追加できます。
- **3 つの言語** — 英語、簡体字中国語、繁体字中国語を内蔵。デフォルトは英語で、「情報」から切り替えられます。
- **アカウントは WebView 内だけ** — 「コミュニティ」タブのサインインは WebView の cookies に保存され、ネイティブ画面がウェブサイトのログイン状態を読み取ったり表示したりすることはありません。ネイティブのアカウントシステムもありません。

## スクリーンショット

<p align="center">
  <img src="docs/screenshots/community.jpg" alt="コミュニティ" width="22%">
  <img src="docs/screenshots/wallet.jpg" alt="ウォレット" width="22%">
  <img src="docs/screenshots/backups.jpg" alt="バックアップ" width="22%">
  <img src="docs/screenshots/about.jpg" alt="概要" width="22%">
</p>

## インストール

IPA は未署名のため、実行するには署名が必要です。

1. [最新の GitHub Release](https://github.com/aircards-org/aircard-next/releases/latest) から AirCard Next の IPA をダウンロードします（ミラー：aircards.org の[インストールガイド](https://aircards.org/ja/guide/#install)）。
2. 以下の 2 つの方法のいずれかで署名してインストールします。
3. iOS から求められた場合は、「設定」でデベロッパ証明書を信頼し、デベロッパモードを有効にして、案内に従って再起動します。
4. AirCard Next を開き、ウェルカム画面を進めます。各手順の詳しい説明は[インストールガイド](https://aircards.org/ja/guide/)をご覧ください。

**方法 1：Xcode で自分で署名する**

Xcode に Apple ID でサインインし、iPhone を接続して、Window → Devices and Simulators から IPA に署名してインストールします。iPhone を選択し、Installed Apps に IPA を追加してください。

**方法 2：サイドロードツール**

[SideStore](https://sidestore.io/)、[AltStore](https://altstore.io/)、[Sideloadly](https://sideloadly.io/) のいずれかで IPA をサイドロードします。選択する方法によっては、初回のサイドロード設定に一度だけコンピュータが必要な場合があります。

公式 AltStore/SideStore ソースを追加すれば、IPA を手動でダウンロードせずにワンタップでインストール・アップデートできます：

```
https://raw.githubusercontent.com/aircards-org/aircard-next/main/apps.json
```

- AltStore: `altstore://source?url=https://raw.githubusercontent.com/aircards-org/aircard-next/main/apps.json`
- SideStore: `sidestore://source?url=https://raw.githubusercontent.com/aircards-org/aircard-next/main/apps.json`

> 無料の Apple ID では、サイドロードしたアプリは 7 日で期限切れになり、同時に有効にできるのは最大 3 つまでです。アプリを削除せず、期限が切れる前に署名を更新してください。

## 使い方

1. **コミュニティ**タブで、aircards.org から気に入ったカードデザインを選びます。
2. ダウンロードして**適用**を選ぶか、代わりに「写真」に保存します。
3. 変更したい Wallet のカードを選んで確定します。書き込み前に元のデザインが自動でバックアップされます。
4. 新しいデザインが Wallet にまだ表示されない場合は、「情報」タブの **SpringBoard を更新**を使ってから Wallet を開き直してください。
5. 変更を取り消すには、**バックアップ**タブを開いて元のデザインをワンタップで復元します。

**Wallet**タブから始めて、カードをスキャンし、「写真」の画像でデザインを変更することもできます。

## コミュニティ

- 🌐 [aircards.org](https://aircards.org/) — カードデザインを閲覧・ダウンロードしたり、自分のデザインを共有したりできます。
- 💬 [Discord](https://discord.gg/tUfT4CRJmH) — 質問やサポート、アプリの更新情報はこちら。

## ソースからビルド

ソースからのビルドには Xcode と [XcodeGen](https://github.com/yonaskolb/XcodeGen) が必要です。Xcode プロジェクトは `project.yml` から生成されます。

```bash
brew install xcodegen
xcodegen generate
open AirCardNext.xcodeproj
```

Xcode で `AirCardNext` スキームを選択してください。または、コマンドラインから未署名の Release 構成をビルドできます。

```bash
xcodebuild build \
  -project AirCardNext.xcodeproj \
  -scheme AirCardNext \
  -configuration Release \
  -sdk iphoneos \
  CODE_SIGNING_ALLOWED=NO
```

アプリの構成については [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)、CI・テスト・署名に関する注意点については [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md) をご覧ください。

## 既知の制限

- **iOS のアップデート** — システムアップデートにより、基盤となる手法が追いつくまでデザイン変更が使えなくなる場合があります。iOS をアップデートする前に元のデザインに戻すことを検討してください。
- **Apple の同期** — Wallet の同期やカードの再追加により、変更したデザインが銀行のデザインで上書きされる場合があります。その場合は再度適用してください。
- **無料の Apple ID** — サイドロードの署名は 7 日で期限切れになり、同時に有効にできるアプリは最大 3 つまでです。
- **WebView 内の Apple Pay** — 「コミュニティ」タブの WebView 内では Apple Pay が使えない場合があり、チェックアウトではカードの手動入力にフォールバックします。
- **ウィジェット** — コントロールセンターウィジェットには iOS 18 以降と正しい署名が必要です。iOS 16–17 では利用できません。
- **ログイン cookies** — コミュニティへのサインインは WebView の cookies に保存されるため、アプリデータの消去や再インストールでウェブサイトからサインアウトされます。

## クレジット

AirCard Next の Wallet、バックアップ、「情報」機能は、huami1314 による Facet v0.2.3 を基に、GPL-3.0 のもと最小限の変更を加えて使用しています。カードデザインの変更は、コミュニティが発見した hotd0g 手法に依存しています。ありがとうございます。

Facet：[github.com/huami1314/Facet](https://github.com/huami1314/Facet) · サードパーティ表示の全文：[NOTICE.md](NOTICE.md)

## ライセンス

AirCard Next は GNU General Public License v3.0（GPL-3.0）のもとでライセンスされています。ライセンス本文は [LICENSE](LICENSE)、サードパーティ表示は [NOTICE.md](NOTICE.md) をご覧ください。

## 免責事項

AirCard Next は Apple とは関係ありません。AirCard Next は、Mak5er による以前の AirCard アプリとも関係ありません。

AirCard Next はデバイスに表示されるカードデザインを変更するもので、カード口座や支払いの仕組みを変更するものではありません。システムファイルの変更にはリスクが伴います。**まずデバイスをバックアップし、自己責任で行ってください。**一部の変更では、アプリの強制終了、リスプリング、またはデバイスの再起動が必要になる場合があります。

本ソフトウェアは GPL-3.0 の条件のもと、無保証で現状のまま提供されます。

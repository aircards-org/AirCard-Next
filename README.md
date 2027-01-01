<p align="center">
  <img src="docs/assets/logo.png" width="96" alt="AirCard Next logo">
</p>

<h1 align="center">AirCard Next</h1>

<p align="center">Replace your Apple Wallet card art on iOS 16 – 27.3. Browse the community, download, apply, back up and restore — all in one app.</p>

<p align="center">
  English | <a href="README.zh-CN.md">简体中文</a> | <a href="README.zh-TW.md">繁體中文</a> | <a href="README.ja.md">日本語</a> | <a href="README.ko.md">한국어</a> | <a href="README.de.md">Deutsch</a> | <a href="README.es.md">Español</a> | <a href="README.pt.md">Português</a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/iOS-16.0%E2%80%9327.3_RC-black?logo=apple&logoColor=white" alt="iOS 16.0-27.3 RC">
  <img src="https://img.shields.io/badge/license-GPL--3.0-orange" alt="License GPL-3.0">
</p>

<p align="center">
  🌐 <a href="https://aircards.org/">aircards.org</a> · 💬 <a href="https://discord.gg/tUfT4CRJmH">Discord</a> · 📖 <a href="https://aircards.org/en/guide/">Install guide</a>
</p>

## Compatibility

AirCard Next requires iOS 16.0 or later. No jailbreak is required.

## Features

- **Community built in** — Browse [aircards.org](https://aircards.org/) in the Community tab, download a card face, and apply it to a Wallet card or save it to Photos without leaving the app.
- **Scan and replace** — Scan the cards in Apple Wallet and replace a card face; the replacement changes the card image displayed on your device.
- **Automatic backup, one-tap restore** — The original card art is backed up before each replacement, and the Backups tab lets you restore it with one tap.
- **Refresh without restarting** — Refresh SpringBoard from the About tab when new card art has not appeared yet, with a session log in the same place for troubleshooting.
- **Three languages** — English, Simplified Chinese and Traditional Chinese are built in; English is the default, and you can switch in About.
- **Your account stays in the web view** — Sign-in for the Community tab lives in WebView cookies, the native screens never read or display your website login state, and there is no native account system.

## Screenshots

<p align="center">
  <img src="docs/screenshots/community.jpg" alt="Community" width="22%">
  <img src="docs/screenshots/wallet.jpg" alt="Wallet" width="22%">
  <img src="docs/screenshots/backups.jpg" alt="Backups" width="22%">
  <img src="docs/screenshots/about.jpg" alt="About" width="22%">
</p>

## Install

The IPA is unsigned, so it needs to be signed before it can run.

1. Download the AirCard Next IPA from the [latest GitHub Release](https://github.com/aircards-org/aircard-next/releases/latest) (mirror: the [install guide](https://aircards.org/en/guide/#install) on aircards.org).
2. Sign and install it with one of the two methods below.
3. If iOS asks, trust the developer certificate in Settings and enable Developer Mode, then restart when prompted.
4. Open AirCard Next and continue past the welcome screen. The [install guide](https://aircards.org/en/guide/) walks through each step in detail.

**Method 1: Sign it yourself with Xcode**

Sign in to Xcode with your Apple ID, connect your iPhone, then sign and install the IPA from Window → Devices and Simulators: select your iPhone and add the IPA under Installed Apps.

**Method 2: Sideloading tools**

Sideload the IPA with [SideStore](https://sidestore.io/), [AltStore](https://altstore.io/) or [Sideloadly](https://sideloadly.io/). First-time sideloading setup may require a computer once, depending on the method you choose.

Or add the official AltStore/SideStore source once, then install and update AirCard Next in one tap — no manual IPA downloads:

```
https://raw.githubusercontent.com/aircards-org/aircard-next/main/apps.json
```

- AltStore: `altstore://source?url=https://raw.githubusercontent.com/aircards-org/aircard-next/main/apps.json`
- SideStore: `sidestore://source?url=https://raw.githubusercontent.com/aircards-org/aircard-next/main/apps.json`

AirCard Next has two access channels and falls back automatically:
worse_query (iOS 26–27.3 beta 1, needs the App Group entitlement
`group.org.aircards.next` to survive signing) and hotd0g (the wider
range). If your signing tool strips or rewrites the App Group, nothing
breaks — worse_query simply reports unavailable and hotd0g is used.
Keep the bundle ID `org.aircards.next`; do not buy a signing
certificate for this app. The route can be changed in
About → Diagnostics → Access Route.

> With a free Apple ID, a sideloaded app expires after 7 days and at most 3 sideloaded apps can be active at once. Refresh the signature before it expires instead of deleting the app.

## Usage

1. In the **Community** tab, pick a card face you like on aircards.org.
2. Download it, then choose **Apply** — or save it to Photos instead.
3. Choose the Wallet card you want to change and confirm the replacement. The original card art is backed up automatically before anything is written.
4. If the new art has not appeared in Wallet yet, use **Refresh SpringBoard** in the About tab, then reopen Wallet.
5. To undo a change, open the **Backups** tab and restore the original card art with one tap.

You can also start from the **Wallet** tab to scan your cards and replace a card face with an image from Photos.

## Community

- 🌐 [aircards.org](https://aircards.org/) — Browse and download card faces, and share your own designs.
- 💬 [Discord](https://discord.gg/tUfT4CRJmH) — Ask questions, get help and follow app updates.

## Build from source

Building from source requires Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen). The Xcode project is generated from `project.yml`:

```bash
brew install xcodegen
xcodegen generate
open AirCardNext.xcodeproj
```

Select the `AirCardNext` scheme in Xcode. Alternatively, build an unsigned Release configuration from the command line:

```bash
xcodebuild build \
  -project AirCardNext.xcodeproj \
  -scheme AirCardNext \
  -configuration Release \
  -sdk iphoneos \
  CODE_SIGNING_ALLOWED=NO
```

See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for how the app is put together and [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md) for CI, tests and signing notes.

## Known limitations

- **iOS updates** — A system update can break card-face replacement until the underlying method catches up. Consider restoring your original card art before updating iOS.
- **Apple sync** — Wallet sync or re-adding a card can overwrite replaced card art with the bank's design; reapply the card face afterwards.
- **Free Apple ID** — Sideloaded signatures expire after 7 days, with at most 3 sideloaded apps active at once.
- **Apple Pay in the web view** — Apple Pay may be unavailable inside the Community tab's web view, so checkout falls back to entering a card manually.
- **Login cookies** — Community sign-in is stored in WebView cookies, so clearing app data or reinstalling the app signs you out of the website.

## Credits

AirCard Next's Wallet, Backups and About features are based on Facet v0.2.3 by huami1314, used under GPL-3.0 with minimal modifications. Card-face replacement relies on the hotd0g method discovered by the community. Thank you.

Facet: [github.com/huami1314/Facet](https://github.com/huami1314/Facet) · Full third-party notices: [NOTICE.md](NOTICE.md)

## License

AirCard Next is licensed under the GNU General Public License v3.0 (GPL-3.0). See [LICENSE](LICENSE) for the license text and [NOTICE.md](NOTICE.md) for third-party notices.

## Disclaimer

AirCard Next is not affiliated with Apple. AirCard Next is not affiliated with the earlier AirCard app by Mak5er.

AirCard Next changes the card art displayed on your device; it does not change your card account or how payments work. Modifying system files carries risk: **back up your device first and proceed at your own risk.** Some changes may require force-quitting the app, respringing, or rebooting the device.

This software is provided as-is, without warranty, under the terms of the GPL-3.0.

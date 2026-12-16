# AirCard Next

[English](README.md) | [简体中文](README.zh-CN.md)

*More languages will be added at the official release.*

![License: GPL-3.0](https://img.shields.io/badge/license-GPL--3.0-blue.svg)
![Platform: iOS 16.0+](https://img.shields.io/badge/platform-iOS%2016.0%2B-lightgrey.svg)
![Status: alpha](https://img.shields.io/badge/status-alpha-orange.svg)

AirCard Next is an iOS companion app for the [aircards.org](https://aircards.org) store. You can browse and buy Apple Wallet card-face art in the app, then apply the purchased art to the cards in Apple Wallet on your iPhone. The app backs up the original card face automatically and can restore it. The core loop is **shop → buy → apply**, in a single flow.

> [!IMPORTANT]
> **Alpha software (v0.1.0).** This version has **not yet been verified end-to-end on a real device**. It was developed on Linux. CI only guarantees that the project builds and that unit tests pass. Expect rough edges, and read [Known Limitations](#known-limitations) before you install it.

> [!WARNING]
> **Applying a card face modifies system files on your device.** Modifying system files carries risk. AirCard Next automatically creates a backup before every apply, and you can restore it with one tap. The first (original) backup cannot be deleted. Use the app at your own risk.

## Features

- **In-app store.** The aircards.org store runs in a WebView and keeps your sign-in across launches. Browsing, sign-in, purchases and your purchased library all reuse the website.
- **Checkout in a separate sheet.** Stripe Checkout opens in its own sheet, with no script injection. When checkout returns to aircards.org, the app detects the purchase and shows a native banner that guides you to apply it.
- **Download interception.** When you download a purchased product on the website, the app takes over and offers three actions: **apply to Wallet**, **save to Photos** or **share**.
- **My Cards (native).** This tab lists your Apple Wallet cards and shows a grid of the card faces you have purchased.
- **One-tap apply flow.** The flow runs in this order:
  1. Choose a Wallet card.
  2. Crop the art to 1536×969.
  3. Confirm.
  4. The app backs up the current card face automatically.
  5. The app writes the new card face.
  6. The app refreshes.
- **Backup & restore.** Every apply is preceded by a backup, and you can restore with one tap. The original backup is protected and cannot be deleted.
- **Tools.** This tab holds entry points for a Facet-style system customization toolset. See [Tools status](#tools-status) for what works today.
- **Settings & About.** Includes the license page, Facet attribution and instructions for obtaining the source code.

### Tools status

| Tool | Status in v0.1 |
|---|---|
| Home Screen (SpringBoard) refresh | ✅ Working |
| In-app log viewer | ✅ Working |
| App icons | 🚧 Entry present, not yet functional |
| Badges | 🚧 Entry present, not yet functional |
| Status bar | 🚧 Entry present, not yet functional |
| Camera options | 🚧 Entry present, not yet functional |
| System options | 🚧 Entry present, not yet functional |
| Call tones | 🚧 Entry present, not yet functional |
| Shortcuts / widgets | 🚧 Entry present, not yet functional |

The entries marked 🚧 are placeholders. They will be completed in later versions.

## Screenshots

Screenshots will be added once the app has been verified on a real device.

| Store | My Cards | Apply flow | Tools | Settings |
|---|---|---|---|---|
| *coming soon* | *coming soon* | *coming soon* | *coming soon* | *coming soon* |

## How it works

AirCard Next is a native SwiftUI shell around a WKWebView. The native side handles only what the website cannot do: replacing Wallet card faces, backup and restore, and the tools.

### Tabs

| Tab | Implementation |
|---|---|
| Store | WKWebView hosting aircards.org, using a persistent website data store |
| My Cards | Native: Wallet cards and a grid of purchased card faces |
| Tools | Native |
| Settings | Native |

### Ways to start the apply flow

There are three entry points, and all of them lead into the same native `ApplyFlow`. None of them require changes to the website:

1. **The native purchased grid**, which is backed by `/api/commerce/me`.
2. **A native Apply button** in the navigation bar. It appears when the current page is a product you have purchased.
3. **Download interception** of purchased products on the website.

### JS Bridge

Web pages can call the app through `window.AirCard.call(method, params)`, for example:

```js
window.AirCard.call('card.applyFromProduct', { productId: '...' })
```

The bridge supports five methods: `app.getInfo`, `card.applyFromProduct`, `nav.open`, `auth.changed` and `ui.haptic`.

- **Who can call it.** Only the **main frame**, loaded over **https**, from the **aircards.org** domain. Calls from any other origin are rejected with `FORBIDDEN_ORIGIN`.
- **What it passes.** The bridge passes only a `productId`. The native side then syncs the WebView cookies and calls the download API itself. Authentication stays server-side, and the large image never passes through JavaScript.
- **Fallback.** If the download API returns `401`, the app falls back to a fetch from the page context.

The bridge is an enhancement path. The full loop also works without any bridge-aware website changes.

### Card-face writing

Card-face writing in v0.1 is the project's own implementation. It contains no Facet source code.

- **Unsandboxed environments (for example, TrollStore).** The app reads and writes the card files directly.
- **Ordinary sideload signing.** The system-file access authorization channel that Facet uses here (the hotd0g mechanism) has **not** been ported yet. At runtime, a capability probe checks whether writing is possible. When it is not, the app says so clearly and offers to save the image instead.

## Build from source

Requirements:

- macOS
- Xcode 16
- [XcodeGen](https://github.com/yonaskolb/XcodeGen)

Steps:

```sh
brew install xcodegen
xcodegen generate
open AirCardNext.xcodeproj
```

Project details:

- Deployment target: iOS 16.0 (iPhone)
- Bundle ID: `org.aircards.AirCardNext`
- Version: 0.1.0

CI runs on GitHub Actions on macOS. On every push, it builds an unsigned IPA and runs the unit tests. Pushing a `v*` tag publishes a Release that contains the IPA, a source archive and SHA-256 checksums.

## Installation (sideloading)

AirCard Next is **not available on the App Store**. It is distributed only as an **unsigned IPA**, which you must sign yourself.

1. Download the IPA from this project's Releases page.
2. Optionally, verify the file against the published SHA-256 checksum.
3. Sign and install the IPA with a sideloading tool such as **SideStore**, **AltStore**, **LiveContainer** or **TrollStore**.
4. When you sign it, the Bundle ID must match the App ID in your provisioning profile. Alternatively, use a wildcard profile.

Notes:

- **Certificate revocation.** Signing certificates can be revoked. If that happens, the app stops launching and you need to re-sign and reinstall it.
- **Which install method can write card faces.** Under ordinary sideload signing, v0.1 cannot write card faces yet (see [Known Limitations](#known-limitations)). An unsandboxed install, such as TrollStore, uses the direct read/write path.

## Relationship to the Aircards website

AirCard Next is a companion app for the aircards.org store.

- **On the website:** your account, the catalog, checkout and your purchased library.
- **Added by the app:** native Wallet apply, backup and restore, and the tools.

Payments go through the website's Stripe Checkout. The app has no in-app purchases and contains no payment secrets or API keys.

## Relationship to Facet & attribution

AirCard Next is inspired by, and designed around, the open-source project **[Facet](https://github.com/huami1314/Facet)** by **huamidev**, which is licensed under GPL-3.0. Facet provides:

- **Wallet card management:** scan, crop, apply, and backup/restore.
- **A system customization toolset:** app icons, badges, status bar, camera options, system options, call tones, Shortcuts/widgets, Home Screen refresh and logs.

AirCard Next is an independent codebase. It adds the following on top of that design:

- the aircards.org store WebView shell;
- the JS Bridge;
- the native purchased card faces grid and one-tap apply;
- the CI/Release pipeline.

**v0.1 contains no Facet source code.** If Facet code is vendored in the future, the following will apply:

- Facet's copyright headers will be retained.
- Changes will be documented in [NOTICE.md](NOTICE.md).

Facet itself credits the following upstream projects, which we acknowledge here as well:

- **hotd0g** by lostfnm (Simon Münch), GPL-3.0
- **blobswap** by YangJiiii / rooootdev
- **NeoSpring** by rooootdev, GPL-3.0
- **AirBeep** by LinkPass888
- **Nugget** by leminlimez

See [NOTICE.md](NOTICE.md) for full details.

## Privacy & Security

- **Card processing stays on the device.** Cropping, backup and writing all happen locally.
- **No keys in the app.** The app bundle contains no secrets or API keys.
- **Payments happen on the website.** They go through aircards.org's Stripe Checkout, not through the app.
- **The bridge is restricted.** Only the aircards.org main frame over https can call it. Every other origin receives `FORBIDDEN_ORIGIN`.
- **Authentication stays server-side.** The bridge passes only product IDs. The app downloads images natively using the WebView session cookies.
- **System file risk is managed.** Modifying system files carries risk. The app backs up automatically before applying, keeps the original backup permanently, and offers one-tap restore.

## Known Limitations

- **Not verified on a real device.** The app was developed on Linux, and CI only guarantees a successful build and passing unit tests. Nothing beyond that has been tested on hardware yet: sideload installation, sign-in, purchase and card-face replacement still need a real-device smoke test.
- **Card-face writing under ordinary sideload signing is not available yet.** The system-file authorization channel (Facet's hotd0g mechanism) has not been ported.
  - When the capability probe reports that writing is unavailable, the app tells you clearly and falls back to saving the image.
  - Two options are under consideration for v0.2: vendoring Facet in a GPL-compliant way, or building an independent channel. That decision has not been made.
- **Apple Pay is likely unavailable.** It will probably not work in a sideloaded WebView. Card payment is the primary checkout method.
- **Email OTP links do not sign you in to the app.** A one-time-password link opened in the system browser does not carry the sign-in into the app. In v0.1, enter the verification code manually instead.
- **Most tools are placeholders.** Only Home Screen refresh and the log viewer work. The other tool entries are not yet functional.
- **The app UI is currently Chinese only.** These docs are available in English and Chinese, but English localization of the app UI is planned for a later version.
- **iPhone only, portrait orientation.**

## Roadmap

- [Fastest launch plan (v0.1)](docs/fastest-launch-plan.md): the scope, limitations, launch steps and acceptance criteria for the current version.
- [Long-term roadmap](docs/long-term-roadmap.md): the path toward native features, the card-writing channel decision, website API evolution, App Store feasibility and risks.

Planned highlights:

| Version | Planned work |
|---|---|
| v0.2 | Complete the card-face writing channel; make all tools functional; offline cache of purchases; in-app update notice; English localization; history of card-face changes |
| v0.3 | Native product list and detail pages; live preview of a card face on a Wallet card |
| v0.4 | Native sign-in; return from checkout via the `aircard://` URL scheme |
| v1.0 | Fully native store |

All of these items are plans, not commitments.

## Contributing

Issues and pull requests are welcome. Detailed contribution guidelines will be published later.

## License

AirCard Next is licensed under the **GNU General Public License v3.0**. See [LICENSE](LICENSE).

For attribution, acknowledgements and source-availability information, see [NOTICE.md](NOTICE.md). Every Release includes the corresponding source archive alongside the IPA.


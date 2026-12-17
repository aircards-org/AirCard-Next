English | [简体中文](README.zh-CN.md)

# AirCard Next

An open-source iOS app that combines the [AirCards community](https://aircards.org/) with Facet’s native Wallet card-face and system customization tools.

**Version:** 0.2.1 · **Bundle ID:** `org.aircards.next` · **Platform:** iOS 16.0+ · **License:** GPL-3.0

> **Build status:** v0.2.0 was verified on a real device. v0.2.1 adds the AirCards app icon and in-app language selection (English by default; switch in About > Language).

## Architecture

AirCard Next is a SwiftUI app with two decoupled parts.

### 1. Community

The first and default tab is a plain `WKWebView` loading [https://aircards.org/](https://aircards.org/).

- There is no native navigation bar. The website owns its header and the top safe area.
- Login and session state live exclusively in WebView cookies.
- The native app never reads or displays website login state.
- There is no native account or JavaScript bridge.
- Stripe checkout and other HTTPS pages stay inside the WebView.
- Popups opened through `window.open` appear in a sheet.

#### Card-face download flow

1. Download a card-face image from the community website.
2. The app intercepts the download and saves the image to `Documents/CommunityDownloads` inside its sandbox.
3. Choose what to do with the downloaded image:
   - **Apply to a Wallet card:** Choose a card, and the image is prefilled in the Wallet Card Face tool.
   - **Save to Photos:** Save the image to the Photos library.

The download directory retains at most 20 files for up to 14 days.

### 2. Tools, Backups & About

These tabs are based on [Facet](https://github.com/huami1314/Facet) v0.2.3 by huami1314, vendored with minimal modifications.

The native tools operate independently of the community website and its login session.

## Features

- Wallet card-face scanning, replacement, backup and restoration
- Custom app icons
- AI Home Organizer
- App badge customization
- Status bar customization
- Camera switches
- System tweaks
- Call recording tone customization
- SpringBoard refresh
- Session log
- Backups center
- Control Center widgets (iOS 18+)

## Requirements

- iOS 16.0 or later
- iOS 18.0 or later for Control Center widgets
- Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen) for building from source
- A suitable signing or sideloading method for installation

Upstream Facet lists compatibility with iOS 16.0–27.3 RC. This is upstream compatibility information, not a verified compatibility range for AirCard Next.

No jailbreak is required. Depending on your signing method, initial sideloading setup may require a computer once.

## Build & install

### Build with XcodeGen

The Xcode project is generated from `project.yml`.



Install XcodeGen, generate the project, and open it in Xcode:

    brew install xcodegen
    xcodegen generate
    open AirCardNext.xcodeproj

Select the `AirCardNext` scheme in Xcode.

Alternatively, build an unsigned Release configuration from the command line:

    xcodebuild build \
      -project AirCardNext.xcodeproj \
      -scheme AirCardNext \
      -configuration Release \
      -sdk iphoneos \
      CODE_SIGNING_ALLOWED=NO

## CI

GitHub Actions runs on `macos-15`, executes unit tests on an iOS simulator, and builds an unsigned Release IPA.

Tagged releases include the following assets:

- Unsigned IPA
- Corresponding source tarball
- `sha256sums.txt`

## Installation

The IPA is **unsigned**. Sign and install it yourself using AltStore, SideStore, Sideloadly, or TrollStore.

Some re-signing tools may rewrite the bundle identifier (`org.aircards.next`) or strip entitlements. This can break widgets (iOS 18+) and the sandbox-token helper.

The **About** tab includes a sandbox token (`blobswap`) helper for installations whose app ID does not match the original.

- `AirCardNext.tipa.entitlements` is retained from upstream Facet for TrollStore packaging. It is not used by CI.

## Tests

- `AirCardNextTests` uses XCTest to cover navigation and download policies. The pure logic is compiled directly into the test bundle.
- `Tests/StatusBarArchiveTests.swift` is a standalone upstream check, not part of the XCTest target. Run it on macOS with:

      scripts/test-status-bar.sh

## Localization

- English
- Simplified Chinese (简体中文)
- Traditional Chinese (繁體中文)

## License and upstream

AirCardNext is licensed under the GNU General Public License v3.0 (GPL-3.0). See [LICENSE](LICENSE).

Based on [Facet v0.2.3](https://github.com/huami1314/Facet) by [huami1314](https://github.com/huami1314).

See [NOTICE.md](NOTICE.md) for third-party notices.

## Known limitations

- **Language:** The app defaults to English and does not follow the system language. Switch between English, Simplified Chinese and Traditional Chinese in About > Language; the Community tab opens aircards.org in the selected language. Widgets follow the system language.
- **Apple Pay:** Apple Pay may be unavailable in `WKWebView`. No scripts are injected. Stripe falls back to card entry, and some 3DS popups are handled in a sheet.
- **Safe area:** The website header must account for the top safe area using `viewport-fit=cover` and `env(safe-area-inset-top)`. Otherwise, it may appear beneath the status bar or Dynamic Island.
- **Downloads:** Downloads require an attachment response, a `download` attribute, or a blob URL. Long-pressing an inline image is not intercepted.
- **Widgets:** Widgets require iOS 18+ and correct signing. They are unavailable on iOS 16–17.
- **Login persistence:** Website sessions rely on cookies only. Clearing app data or reinstalling the app logs you out.

## Disclaimer

Modifying system files is unofficial. **Back up your device first and proceed at your own risk.**

Some changes may require force-quitting the app, respringing, or rebooting the device.

This software is provided as-is, without warranty, under the terms of the GPL-3.0.

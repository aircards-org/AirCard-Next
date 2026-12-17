# Architecture

AirCard Next is a SwiftUI app with two decoupled parts. The bottom tab bar is
Community / Wallet / Backups / About.

- **Version:** 0.2.2 (build 3)
- **Bundle ID:** `org.aircards.next`
- **Platform:** iOS 16.0+ (Control Center widgets iOS 18.0+)
- **License:** GPL-3.0

## 1. Community

The first and default tab is a plain `WKWebView` loading
[https://aircards.org/](https://aircards.org/).

- There is no native navigation bar. The website owns its header and the top
  safe area.
- Login and session state live in WebView cookies.
- The native app never reads or displays website login state.
- There is no native account and no JavaScript bridge.
- Stripe checkout and other HTTPS pages stay inside the WebView.
- Popups opened through `window.open` appear in a sheet.

### Card-face download flow

1. Download a card-face image from the community website.
2. The app intercepts the download and saves the image to
   `Documents/CommunityDownloads` inside its sandbox.
3. Choose what to do with the downloaded image:
   - **Apply to a Wallet card:** Choose a card, and the image is prefilled in
     the Wallet Card Face tool.
   - **Save to Photos:** Save the image to the Photos library.

The download directory retains at most 20 files for up to 14 days.

### WebView behavior notes

- **Apple Pay:** Apple Pay may be unavailable in `WKWebView`. No scripts are
  injected. Stripe falls back to card entry, and some 3DS popups are handled
  in a sheet.
- **Safe area:** The website header must account for the top safe area using
  `viewport-fit=cover` and `env(safe-area-inset-top)`. Otherwise, it may
  appear beneath the status bar or Dynamic Island.
- **Downloads:** Downloads require an attachment response, a `download`
  attribute, or a blob URL. Long-pressing an inline image is not intercepted.
- **Login persistence:** Website sessions rely on cookies. Clearing app data
  or reinstalling the app logs the user out of the website.

## 2. Wallet, Backups & About

These tabs are based on [Facet](https://github.com/huami1314/Facet) v0.2.3 by
huami1314, vendored with minimal modifications. See [NOTICE.md](../NOTICE.md)
for the modification list and third-party notices.

- The Wallet tab opens the Wallet card-face page directly, with no
  intermediate menu.
- The Backups tab is the backup center for original card art, with one-tap
  restore.
- The About tab holds the language picker, SpringBoard refresh, the session
  log, and a sandbox token (`blobswap`) helper for installations whose app ID
  does not match the original.
- The native side operates independently of the community website and its
  login session.

## Localization

- English (default; the app does not follow the system language)
- Simplified Chinese (简体中文)
- Traditional Chinese (繁體中文)

Switch in About > Language; the Community tab opens aircards.org in the
selected language. Widgets follow the system language.

## Signing-related structure

- Some re-signing tools may rewrite the bundle identifier
  (`org.aircards.next`) or strip entitlements. This can break widgets
  (iOS 18+) and the sandbox-token helper.
- `AirCardNext.tipa.entitlements` is retained from upstream Facet for
  TrollStore packaging. It is not used by CI.
- The current app icon remains upstream Facet placeholder artwork and is
  awaiting replacement (see NOTICE.md). README screenshots are still to be
  added.

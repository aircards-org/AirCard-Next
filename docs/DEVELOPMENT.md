# Development

## Requirements

- iOS 16.0 or later to run the app (iOS 18.0 or later for Control Center
  widgets)
- Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen) for building
  from source
- A suitable signing or sideloading method for installation

Upstream Facet lists compatibility with iOS 16.0–27.3 RC. Community reports
say iOS 27.3 final and 27.4 beta 1 also work, but neither has been confirmed
upstream yet — beta releases can break card-face replacement at any time.

No jailbreak is required. Depending on the signing method, initial
sideloading setup may require a computer once.

## Build with XcodeGen

The Xcode project is generated from `project.yml`. Install XcodeGen, generate
the project, and open it in Xcode:

```bash
brew install xcodegen
xcodegen generate
open AirCardNext.xcodeproj
```

Select the `AirCardNext` scheme in Xcode.

Alternatively, build an unsigned Release configuration from the command line:

```bash
xcodebuild build \
  -project AirCardNext.xcodeproj \
  -scheme AirCardNext \
  -configuration Release \
  -sdk iphoneos \
  CODE_SIGNING_ALLOWED=NO
```

The marketing version and build number live in `project.yml`
(`MARKETING_VERSION` / `CURRENT_PROJECT_VERSION`); the README version badge
is static and must be updated by hand when the version changes.

## CI

GitHub Actions (`.github/workflows/build.yml`) runs on `macos-15` on push,
pull request and manual dispatch. It selects an Xcode installation, installs
XcodeGen, generates the project, runs unit tests on an iOS simulator, builds
an unsigned Release IPA, and uploads it as a workflow artifact retained for
14 days.

Tagged releases (`.github/workflows/release.yml`, tags matching `v*`) run the
same test and build steps with the marketing version taken from the tag, and
publish a GitHub Release with:

- Unsigned IPA
- Corresponding source tarball
- `sha256sums.txt`

## Installation notes

The IPA is **unsigned**. Sign and install it yourself using AltStore,
SideStore, Sideloadly, or TrollStore.

Some re-signing tools may rewrite the bundle identifier
(`org.aircards.next`) or strip entitlements. This can break widgets
(iOS 18+) and the sandbox-token helper.

The **About** tab includes a sandbox token (`blobswap`) helper for
installations whose app ID does not match the original.

- `AirCardNext.tipa.entitlements` is retained from upstream Facet for
  TrollStore packaging. It is not used by CI.

## Tests

- `AirCardNextTests` uses XCTest to cover navigation and download policies.
  The pure logic is compiled directly into the test bundle.
- `Tests/StatusBarArchiveTests.swift` is a standalone upstream check, not
  part of the XCTest target. Run it on macOS with:

  ```bash
  scripts/test-status-bar.sh
  ```

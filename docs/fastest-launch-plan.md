# AirCard Next Fastest Launch Plan (v0.1)

> **Goal:** Get the complete loop working as soon as possible: browse Aircards card faces in the app → purchase → download → replace an Apple Wallet card face in one tap. Other features will be discussed later.
>
> Plan and UI designed by Opus 5.5, executed by GPT 6.3 Astra, finalized 2026-12-16.

## Approach: native shell + WebView bridge

We will not do a large, all-encompassing native rewrite.

- **Reused from the website:** store browsing, sign-in, purchasing and purchased items all reuse the existing aircards.org mobile pages, hosted in a WKWebView.
- **Native side:** handles only what the website cannot do, namely Wallet card-face replacement, backup and restore, and the toolset.

The two sides communicate through a JS Bridge.

The loop does not depend on any changes to the website's front end. Three entry points all lead into the same `ApplyFlow(productId)`:

1. The native "Purchased card faces" grid, which calls `/api/commerce/me`.
2. An "Apply" button in the WebView's native navigation bar, shown when the current page is a purchased product.
3. Native interception when the user taps "Download" on the web page.

The Bridge is an enhancement path. If the website front end later adds a "one-tap card-face change" button, the experience improves. Without it, everything still works.

## Scope of this release

- **Tabs.** There are four tabs:
  - Store (WebView);
  - My Cards (native: Wallet cards / purchased card faces);
  - Tools (native);
  - Settings (native).
- **WebView store.** Includes:
  - persistent sign-in (`WKWebsiteDataStore.default`);
  - a native navigation bar;
  - a progress bar;
  - pull-to-refresh;
  - error states.
- **Stripe Checkout.** Opens in a separate sheet with no script injection, to keep the possibility of Apple Pay.
  - Returning to aircards.org counts as the end of checkout.
  - A `/me` diff detects a successful purchase and shows an "Apply now" banner.
- **Download interception.** The native side takes over downloads from `/api/commerce/products/{id}/download` and attachment downloads, and offers three actions: apply to Wallet, save to Photos, share.
- **Bridge.** Five methods: `app.getInfo`, `card.applyFromProduct`, `nav.open`, `auth.changed`, `ui.haptic`. Only the main frame, over https, on the aircards.org domain may call them.
- **Fetching the delivered image.**
  - The Bridge passes only a productId.
  - The native side syncs the WebView cookies and then calls the download endpoint. Authentication stays server-side, and the large image does not go through JS.
  - On a 401, a fetch from the page context is used as a fallback.
- **Native card management.** Includes:
  - native purchased card faces;
  - the Wallet card list;
  - ApplyFlow (choose card → crop to 1536×969 → confirm → back up → write → refresh);
  - backup and restore (the first original backup cannot be deleted).
- **Tools page.**
  - Home Screen refresh and logs are usable.
  - Facet's other tools (app icons, badges, status bar, camera, system options, call tones, widgets) keep their entry points and will be completed in later versions.
- **Settings / About / GPL-3.0 license page.** Includes Facet attribution and instructions for obtaining the source.
- **CI.** GitHub Actions macOS CI builds an unsigned IPA. A tag triggers a Release containing the IPA, a source archive and sha256, which satisfies GPL distribution requirements.

## What was cut

The following items were cut. All of them move to the [long-term roadmap](long-term-roadmap.md):

- native product list / detail / payment;
- native in-app sign-in;
- push notifications;
- iPad / landscape;
- English localization;
- unverified tool items;
- a card-face editor;
- automatic update checks;
- analytics / tracking.

## Known limitations (must be stated clearly for v0.1)

- **Not verified on a real device.** The development machine runs Linux, and CI only guarantees compilation and unit tests. The full chain still needs a real-device smoke test: sideload installation, sign-in, purchase and card-face replacement.
- **Card-face writing channel.**
  - **Covered:** the v0.1 native implementation covers the direct read/write path in unsandboxed environments (TrollStore, etc.).
  - **Not covered:** under ordinary sideload signing, the system-file access authorization channel (Facet's hotd0g mechanism) has not been ported yet. When the capability probe reports it as unavailable, the app tells the user clearly and degrades to saving the image.
  - **Pending decision:** how to port it (GPL-compliant vendoring of Facet code, or an in-house channel) is the top decision for v0.2.
- **Apple Pay.** It is very likely unavailable in a sideloaded WebView. Checkout relies mainly on card-number payment.
- **OTP email links.** When an OTP email link is opened in the system browser, the sign-in state does not carry into the app. v0.1 guides the user to enter the verification code manually.

## Launch steps

1. Build the IPA with CI, then sideload it onto a real device for a smoke test (sign in → purchased → apply → restore).
2. Make one real small-amount Stripe purchase to verify the Checkout sheet and the return banner.
3. Fix the smoke-test issues, tag `v0.1.0`, and attach the IPA, source archive and sha256 to the Release.
4. Write distribution instructions that clearly explain the signing method and how to re-sign (the certificate may be revoked).

## Acceptance criteria (real device)

1. After signing in, killing and relaunching the app keeps the user signed in, and the purchased list matches the web page.
2. The "Purchase successful" banner appears within 3 seconds of purchase.
3. The loop completes a card-face change in ≤6 taps, and the card face in Wallet is updated.
4. An automatic backup is made before applying, and after a restore the card matches the original.
5. Web downloads are intercepted, and all three actions work.
6. Calling the Bridge from a non-aircards.org page returns `FORBIDDEN_ORIGIN`.
7. In airplane mode, the store shows an error state, while local card faces and backups remain usable.
8. The Release contains the IPA, source archive and sha256, and the About page has complete GPL and Facet attribution.


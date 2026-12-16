# AirCard Next Long-Term Roadmap

> Plan designed by Opus 5.5, finalized 2026-12-16. For the fastest version (v0.1), see the [Fastest Launch Plan](fastest-launch-plan.md).

## Path to native

| Version | Content |
|---|---|
| v0.2 | Complete the card-face writing authorization channel (see below); make the Tools page fully usable; offline cache of purchases; in-app update notice (GitHub Releases API); English localization; timeline of card-face change history |
| v0.3 | Native product list and detail (based on `/api/commerce/products`), with the WebView responsible only for sign-in / payment / account; live preview of a product's card face on a Wallet card ("try it on") |
| v0.4 | Native sign-in (depends on an app token endpoint); Checkout switches to ASWebAuthenticationSession with an `aircard://` callback; the main WebView is reduced to "Account & Help" |
| v1.0 | Fully native store; the WebView keeps only legal pages and campaign pages; the Bridge enters maintenance mode (protocol stays backward compatible, controlled by a `v` field) |

## Top decision for v0.2: the card-face writing channel

Under ordinary sideload signing, Facet obtains system-file access authorization through the hotd0g mechanism. There are two options:

1. **GPL-compliant vendoring.** Bring Facet's source code (GPL-3.0) into this repository. Retain the copyright headers, mark modifications, and attach source to each Release.
   - This repository is already released under GPL-3.0, so compliance cost is lowest.
   - Functionality is most complete, including all tool modules.
2. **In-house channel.** Re-implement authorization and writing based on publicly known principles.
   - The workload is large.
   - The real-device debugging cycle is long.

Option 1 is recommended. The decision rests with the project maintainer, on two points:

- whether to accept GPL-3.0 for the repository as a whole (already being followed);
- whether Facet code may enter this repository.

## Feature evolution

- **Card-face bundles:** purchase once, apply in bulk to multiple cards.
- **Automatic recommendations:** suggest card faces by card issuer / color.
- **Widgets and Shortcuts:** a widget showing the current card face; a "random card face" Shortcuts action.
- **iCloud sync of the backup manifest:** the images themselves remain local.
- **The full Facet toolset:** app icons, badges, status bar, camera options, system options, call tones, Control Center widgets.

## Website API evolution (to-do; the backend is not changed in this repository)

1. **App sign-in endpoints.**
   - `POST /api/app/auth/otp/start` and `/verify` → `{accessToken, refreshToken, expiresIn}`.
   - `POST /api/app/auth/refresh`.
   - The Bearer token is not subject to Origin same-origin checks.
2. **JSON download metadata.** `GET /api/commerce/products/{id}/download?format=json` → `{url (short-lived signed), sha256, width, height, bytes, mime}`.
3. **Checkout status.** `GET /api/commerce/checkout/{sessionId}/status` replaces the `/me` diff for determining the payment result.
4. **Return to app.** Checkout supports `return=app`, with success/cancel returning to `aircard://checkout/done?sid=`.
5. **Product metadata.** Add `aspectRatio`, `previewUrl`, `walletCompatible` and `updatedAt`.
6. **Website front end.**
   - Show a "one-tap card-face change" button when `window.AirCard` exists.
   - Add a stable `data-product-id` to product pages.
7. **App config.** `GET /api/app/config` delivers the minimum supported version, feature flags, announcements and the domain allowlist.

## App Store feasibility

The current form cannot be listed on the App Store. Listing would require two separate products, for the following reasons:

- **Card-face modification and GPL.** Card-face modification relies on system-level mechanisms, which violates App Review guidelines 2.5.1/2.5.2. In addition, GPL-3.0 conflicts with the App Store terms (precedent: VLC). The sideloaded version is the main line.
- **WebView shell and digital goods.**
  - A pure WebView shell triggers guideline 4.2 (minimum functionality).
  - Under 3.1.1, digital goods must use IAP. The US external-link policy is changing and needs a separate assessment.
- **If listed, as a separate product.**
  - It would need a separate target/brand containing no Facet code.
  - Its substantive native features would be: a card-face gallery and realistic Wallet preview, wallpaper generation and export, widgets, and favorites sync.
  - Purchasing would switch to IAP (requires server-side receipt validation) or to external links in regions where that is compliant.
- **Architectural constraint.** From v0.3 on, the Commerce module must not depend on FacetCore, so that an App Store version can reuse DesignSystem and Commerce.

## Risks

- **System updates patch the writing mechanism.** Mitigation: probe capabilities at launch; when the mechanism is unavailable, tell the user clearly and degrade to saving the image.
- **Website redesign (routes / auth domain / CSP).** Mitigation: maintain ProductRouteMatcher centrally, with unit tests; deliver the allowlist via config in the future.
- **Signing certificate revocation.** Mitigation: the distribution instructions explain how to re-sign.
- **GPL.** Every Release must attach the corresponding source. Omitting it is a violation.
- **User risk.** Mitigation: mandatory automatic backup, a disclaimer confirmation on first use, and one-tap restore of everything.

# NOTICE

## AirCard Next

AirCard Next is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License as published by the Free Software Foundation, version 3 of the License (GPL-3.0).

This program is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the GNU General Public License for more details.

The full license text is in [LICENSE](LICENSE). It is also available at <https://www.gnu.org/licenses/gpl-3.0.html>.

## Facet attribution

AirCard Next is inspired by, and designed around, **Facet**:

- Project: Facet
- Author: huamidev
- Source: <https://github.com/huami1314/Facet>
- License: GNU General Public License v3.0

The following parts of AirCard Next follow the design of Facet:

- **Wallet card management:** scanning, cropping, applying, and backup/restore.
- **The system customization toolset:** app icons, badges, status bar, camera options, system options, call tones, Shortcuts/widgets, Home Screen refresh and logs.

We thank huamidev and the Facet contributors for publishing their work as free software.

## Upstream acknowledgements

Facet credits the following upstream projects and authors. AirCard Next acknowledges them as well:

| Project | Author(s) | License (where stated) |
|---|---|---|
| hotd0g | lostfnm (Simon Münch) | GPL-3.0 |
| blobswap | YangJiiii / rooootdev | — |
| NeoSpring | rooootdev | GPL-3.0 |
| AirBeep | LinkPass888 | — |
| Nugget | leminlimez | — |

A dash (—) means the license is not recorded here. Refer to each project's own repository for its licensing terms.

## Relationship and modification statement (GPL-3.0, Section 5)

AirCard Next is an independent codebase. In addition to the Facet-inspired design described above, it contributes the following original work:

- a WebView shell for the aircards.org store;
- a JavaScript bridge (`window.AirCard`);
- a native grid of purchased card faces and a one-tap apply flow;
- a CI/Release pipeline that builds an unsigned IPA and publishes it together with its source.

**Version 0.1 contains no Facet source code.** No Facet files have been copied, vendored or modified in this release. v0.1 has its own card-face writing implementation. That implementation covers direct read/write in unsandboxed environments only. The system-file access authorization channel that Facet uses under ordinary sideload signing (the hotd0g mechanism) has not been ported.

### Future vendoring

The project will decide in v0.2 between two options:

- vendoring Facet code in a GPL-compliant way; or
- building an independent authorization channel.

If any Facet code (or code from the upstream projects listed above) is incorporated in the future, the following will apply:

- The original copyright and license headers in those files will be retained.
- Each modified file will carry a prominent notice that it was modified, together with the relevant date.
- This NOTICE file will be updated to list the incorporated components, their origin and a summary of the changes made.

## Binary distribution and corresponding source

AirCard Next is distributed as an IPA through GitHub Releases. Under GPL-3.0, anyone who distributes the binary must also make the Corresponding Source available. To meet this requirement:

- Every tagged Release (`v*`) attaches three items: the IPA, a source archive of the exact code used to build it, and SHA-256 checksums.
- A Release that lacks its corresponding source archive does not comply with the license.
- If you redistribute an AirCard Next IPA, including a re-signed one, you must also provide the corresponding source under the terms of GPL-3.0.

## Trademarks

Apple, Apple Wallet, Apple Pay, iPhone and App Store are trademarks of Apple Inc. Stripe is a trademark of Stripe, Inc. AirCard Next is not affiliated with or endorsed by Apple Inc. or Stripe, Inc.


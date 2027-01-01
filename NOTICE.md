# AirCard Next — Notices & Acknowledgments

AirCard Next is licensed under the GNU General Public License v3.0 (GPL-3.0).
See [LICENSE](LICENSE) for the license text.

## Upstream project: Facet

AirCard Next is based on [Facet](https://github.com/huami1314/Facet), an open-source project by huami1314.

- **Vendored version:** v0.2.3
- **Author:** huami1314
- **License:** GPL-3.0
- **Source:** https://github.com/huami1314/Facet

The Tools, Backups and About tabs are vendored from Facet with minimal modifications.

### Modifications

- Added the Community tab using `WKWebView`.
- Updated application branding and bundle ID (`org.aircards.next`).
- Added download handoff from the Community tab to the Wallet Card Face tool and Photos.
- Added localization entries.
- Translated source code comments.

The current app icon remains upstream Facet placeholder artwork and is awaiting replacement.

## Third-party notices

### hotd0g

Copyright (C) 2026 Simon Münch (lostfnm)

- **License:** GPL-3.0
- **Source:** https://github.com/lostfnm/hotd0g

### worse_query / WQ Files

- **Technique:** worse_query by Taj C (forcequit) — https://github.com/forcequitOS/worse_query
- **Adapted from:** WQ Files as vendored by [missuo/aircard-ios](https://github.com/missuo/aircard-ios)
- **License:** GPL-3.0-or-later
- **Modifications:** only the minimal grant subset is vendored
  (`Sources/Access/WorseQuery.{h,m}`): App Group token-cache swap with
  marker/lock recovery, container query, grant verification. The general
  file-manager layer, scan/backup machinery and UI are not included.
  Marker/lock file names are namespaced to AirCard Next.

### NeoSpring

- **Authors:** rooootdev, neonmodder123, skadz108
- **Adaptation:** Via GestaltX
- **License:** GPL-3.0
- **Source:** https://github.com/rooootdev/neospring

### AirBeep

- **Author:** LinkPass888
- **Contributions:** Call recording tone paths, silent audio assets and hotd0g shim structure.
- **Source:** https://github.com/LinkPass888/AirBeep

### Nugget / GoldenNugget

- **Authors:** leminlimez / GoldensHQ
- **Contributions:** Status bar override structure and preference key references.
- **Source:** https://github.com/leminlimez/Nugget

## Additional in-app credits

The following projects and contributors are also credited in the app:

| Project | Contributors | License |
| --- | --- | --- |
| blobswap | YangJiiii, rooootdev | GPL-3.0 |
| WCLab | huami1314 | GPL-3.0 |
| Ketamine | Nouvborne | GPL-3.0 |
| AirCard-iOS | Johnny Franks | MIT |
| AirliftSilence | YiHoooong | MIT |
| Device Toolbox AI Home Organizer | Baby/ios151 | — |

## No endorsement

Attribution to the projects, authors and contributors listed above does not imply their endorsement of AirCard Next.

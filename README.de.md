<p align="center">
  <img src="docs/assets/logo.png" width="96" alt="AirCard Next Logo">
</p>

<h1 align="center">AirCard Next</h1>

<p align="center">Ersetze deine Apple Wallet-Kartendesigns unter iOS 16 – 27.3, mit automatischer Sicherung und Wiederherstellung mit einem Tippen.</p>

<p align="center">
  <a href="README.md">English</a> | <a href="README.zh-CN.md">简体中文</a> | <a href="README.zh-TW.md">繁體中文</a> | <a href="README.ja.md">日本語</a> | <a href="README.ko.md">한국어</a> | Deutsch | <a href="README.es.md">Español</a> | <a href="README.pt.md">Português</a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/iOS-16.0%E2%80%9327.3_RC-black?logo=apple&logoColor=white" alt="iOS 16.0-27.3 RC">
  <img src="https://img.shields.io/badge/version-0.2.4-green" alt="Version 0.2.4">
  <img src="https://img.shields.io/badge/license-GPL--3.0-orange" alt="License GPL-3.0">
</p>

<p align="center">
  🌐 <a href="https://aircards.org/">aircards.org</a> · 💬 <a href="https://discord.gg/tUfT4CRJmH">Discord</a> · 📖 <a href="https://aircards.org/de/guide/">Installationsanleitung</a>
</p>

## Kompatibilität

AirCard Next erfordert iOS 16.0 oder neuer, und Widgets für das Kontrollzentrum erfordern iOS 18.0 oder neuer. Ein Jailbreak ist nicht nötig.

## Funktionen

- **Community direkt integriert** — Durchstöbere [aircards.org](https://aircards.org/) im Tab „Community“, lade ein Kartendesign herunter und wende es auf eine Wallet-Karte an oder speichere es in Fotos, ohne die App zu verlassen.
- **Scannen und ersetzen** — Scanne die Karten in Apple Wallet und ersetze ein Kartendesign; ersetzt wird das auf deinem Gerät angezeigte Kartenbild.
- **Automatische Sicherung, Wiederherstellung mit einem Tippen** — Das Originaldesign wird vor jedem Ersetzen gesichert, und im Tab „Backups“ kannst du es mit einem Tippen wiederherstellen.
- **Aktualisieren ohne Neustart** — Aktualisiere SpringBoard über den Tab „About“, wenn das neue Kartendesign noch nicht erscheint; dort findest du auch ein Sitzungsprotokoll zur Fehlersuche.
- **Widgets für das Kontrollzentrum** — Füge unter iOS 18 und neuer Widgets zum Kontrollzentrum hinzu.
- **Drei Sprachen** — Englisch, vereinfachtes Chinesisch und traditionelles Chinesisch sind integriert; Standard ist Englisch, und wechseln kannst du unter „About“.
- **Dein Konto bleibt in der Webansicht** — Die Anmeldung für den Tab „Community“ liegt in den WebView-Cookies, die nativen Bildschirme lesen oder zeigen deinen Website-Anmeldestatus nie an, und es gibt kein natives Kontensystem.

## Screenshots

<p align="center">
  <img src="docs/screenshots/community.jpg" alt="Community" width="22%">
  <img src="docs/screenshots/wallet.jpg" alt="Wallet" width="22%">
  <img src="docs/screenshots/backups.jpg" alt="Backups" width="22%">
  <img src="docs/screenshots/about.jpg" alt="Info" width="22%">
</p>

## Installation

Die IPA ist unsigniert und muss daher signiert werden, bevor sie laufen kann.

1. Lade die AirCard Next-IPA aus dem [neuesten GitHub-Release](https://github.com/aircards-org/aircard-next/releases/latest) herunter (Spiegel: die [Installationsanleitung](https://aircards.org/de/guide/#install) auf aircards.org).
2. Signiere und installiere sie mit einer der beiden Methoden unten.
3. Wenn iOS dich dazu auffordert, vertraue dem Entwicklerzertifikat in den Einstellungen, aktiviere den Entwicklermodus und starte das Gerät neu, wenn du dazu aufgefordert wirst.
4. Öffne AirCard Next und gehe über den Willkommensbildschirm hinaus weiter. Die [Installationsanleitung](https://aircards.org/de/guide/) führt dich im Detail durch jeden Schritt.

**Methode 1: Selbst mit Xcode signieren**

Melde dich in Xcode mit deiner Apple ID an, verbinde dein iPhone und signiere und installiere die IPA dann über Window → Devices and Simulators: Wähle dein iPhone aus und füge die IPA unter Installed Apps hinzu.

**Methode 2: Sideloading-Tools**

Installiere die IPA per Sideloading mit [SideStore](https://sidestore.io/), [AltStore](https://altstore.io/) oder [Sideloadly](https://sideloadly.io/). Je nach gewählter Methode kann die erstmalige Einrichtung des Sideloadings einmal einen Computer erfordern.

Oder füge die offizielle AltStore/SideStore-Quelle hinzu und installiere und aktualisiere AirCard Next mit einem Tipp — ohne IPA manuell herunterzuladen:

```
https://raw.githubusercontent.com/aircards-org/aircard-next/main/apps.json
```

- AltStore: `altstore://source?url=https://raw.githubusercontent.com/aircards-org/aircard-next/main/apps.json`
- SideStore: `sidestore://source?url=https://raw.githubusercontent.com/aircards-org/aircard-next/main/apps.json`

> Mit einer kostenlosen Apple ID läuft eine per Sideloading installierte App nach 7 Tagen ab, und es können höchstens 3 solcher Apps gleichzeitig aktiv sein. Aktualisiere die Signatur, bevor sie abläuft, statt die App zu löschen.

## Verwendung

1. Wähle im Tab **„Community“** auf aircards.org ein Kartendesign aus, das dir gefällt.
2. Lade es herunter und wähle dann **Apply** — oder speichere es stattdessen in Fotos.
3. Wähle die Wallet-Karte aus, die du ändern möchtest, und bestätige das Ersetzen. Das Originaldesign wird automatisch gesichert, bevor etwas geschrieben wird.
4. Wenn das neue Design in Wallet noch nicht erscheint, nutze **Refresh SpringBoard** im Tab „About“ und öffne Wallet dann erneut.
5. Um eine Änderung rückgängig zu machen, öffne den Tab **„Backups“** und stelle das Originaldesign mit einem Tippen wieder her.

Du kannst auch im Tab **„Wallet“** beginnen, deine Karten scannen und ein Kartendesign durch ein Bild aus Fotos ersetzen.

## Community

- 🌐 [aircards.org](https://aircards.org/) — Durchstöbere und lade Kartendesigns herunter und teile deine eigenen Entwürfe.
- 💬 [Discord](https://discord.gg/tUfT4CRJmH) — Stelle Fragen, hol dir Hilfe und verfolge App-Updates.

## Aus dem Quellcode bauen

Zum Bauen aus dem Quellcode brauchst du Xcode und [XcodeGen](https://github.com/yonaskolb/XcodeGen). Das Xcode-Projekt wird aus `project.yml` generiert:

```bash
brew install xcodegen
xcodegen generate
open AirCardNext.xcodeproj
```

Wähle in Xcode das Scheme `AirCardNext`. Alternativ kannst du eine unsignierte Release-Konfiguration über die Kommandozeile bauen:

```bash
xcodebuild build \
  -project AirCardNext.xcodeproj \
  -scheme AirCardNext \
  -configuration Release \
  -sdk iphoneos \
  CODE_SIGNING_ALLOWED=NO
```

Wie die App aufgebaut ist, steht in [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md), Hinweise zu CI, Tests und Signierung in [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md) (beide auf Englisch).

## Bekannte Einschränkungen

- **iOS-Updates** — Ein Systemupdate kann das Ersetzen von Kartendesigns außer Kraft setzen, bis die zugrunde liegende Methode nachzieht. Erwäge, vor einem iOS-Update dein Originaldesign wiederherzustellen.
- **Apple-Synchronisierung** — Die Wallet-Synchronisierung oder das erneute Hinzufügen einer Karte kann ein ersetztes Kartendesign mit dem Design deiner Bank überschreiben; wende das Kartendesign danach erneut an.
- **Kostenlose Apple ID** — Sideloading-Signaturen laufen nach 7 Tagen ab, und es können höchstens 3 per Sideloading installierte Apps gleichzeitig aktiv sein.
- **Apple Pay in der Webansicht** — Apple Pay ist in der Webansicht des Tabs „Community“ möglicherweise nicht verfügbar, sodass du beim Bezahlen auf die manuelle Eingabe einer Karte zurückfällst.
- **Widgets** — Widgets für das Kontrollzentrum erfordern iOS 18 oder neuer und eine korrekte Signierung; unter iOS 16–17 sind sie nicht verfügbar.
- **Anmelde-Cookies** — Die Community-Anmeldung wird in WebView-Cookies gespeichert, sodass das Löschen der App-Daten oder eine Neuinstallation der App dich von der Website abmeldet.

## Danksagung

Die Funktionen für Wallet, Backups und About von AirCard Next basieren auf Facet v0.2.3 von huami1314, verwendet unter GPL-3.0 mit minimalen Änderungen. Das Ersetzen der Kartendesigns beruht auf der von der Community entdeckten hotd0g-Methode. Vielen Dank.

Facet: [github.com/huami1314/Facet](https://github.com/huami1314/Facet) · Vollständige Hinweise zu Drittanbieter-Software: [NOTICE.md](NOTICE.md)

## Lizenz

AirCard Next ist unter der GNU General Public License v3.0 (GPL-3.0) lizenziert. Den Lizenztext findest du in [LICENSE](LICENSE) und die Hinweise zu Drittanbieter-Software in [NOTICE.md](NOTICE.md).

## Haftungsausschluss

AirCard Next steht in keiner Verbindung zu Apple. AirCard Next steht auch in keiner Verbindung zur früheren AirCard-App von Mak5er.

AirCard Next ändert das auf deinem Gerät angezeigte Kartendesign; es ändert weder dein Kartenkonto noch die Funktionsweise von Zahlungen. Das Ändern von Systemdateien ist mit Risiken verbunden: **Sichere dein Gerät zuerst und handle auf eigenes Risiko.** Manche Änderungen erfordern möglicherweise, die App zwangsweise zu beenden, einen Respring auszuführen oder das Gerät neu zu starten.

Diese Software wird im Ist-Zustand und ohne Gewährleistung gemäß den Bedingungen der GPL-3.0 bereitgestellt.

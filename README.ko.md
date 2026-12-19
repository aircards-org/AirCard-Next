<p align="center">
  <img src="docs/assets/logo.png" width="96" alt="AirCard Next logo">
</p>

<h1 align="center">AirCard Next</h1>

<p align="center">iOS 16 – 27.3에서 Apple Wallet 카드 디자인을 바꾸세요. 커뮤니티 둘러보기, 다운로드, 적용, 백업, 복원까지 하나의 앱에서.</p>

<p align="center">
  <a href="README.md">English</a> | <a href="README.zh-CN.md">简体中文</a> | <a href="README.zh-TW.md">繁體中文</a> | <a href="README.ja.md">日本語</a> | 한국어 | <a href="README.de.md">Deutsch</a> | <a href="README.es.md">Español</a> | <a href="README.pt.md">Português</a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/iOS-16.0%E2%80%9327.3_RC-black?logo=apple&logoColor=white" alt="iOS 16.0-27.3 RC">
  <img src="https://img.shields.io/badge/version-0.2.4-green" alt="Version 0.2.4">
  <img src="https://img.shields.io/badge/license-GPL--3.0-orange" alt="License GPL-3.0">
</p>

<p align="center">
  🌐 <a href="https://aircards.org/">aircards.org</a> · 💬 <a href="https://discord.gg/tUfT4CRJmH">Discord</a> · 📖 <a href="https://aircards.org/ko/guide/">설치 가이드</a>
</p>

## 호환성

AirCard Next는 iOS 16.0 이상이 필요하며, 제어 센터 위젯은 iOS 18.0 이상이 필요합니다. 탈옥은 필요하지 않습니다.

## 기능

- **커뮤니티 내장** — 커뮤니티 탭에서 [aircards.org](https://aircards.org/)를 둘러보고 카드 디자인을 다운로드해, 앱을 떠나지 않고 Wallet 카드에 적용하거나 사진에 저장할 수 있습니다.
- **스캔하고 교체** — Apple Wallet의 카드를 스캔해 카드 디자인을 교체합니다. 바뀌는 것은 기기에 표시되는 카드 이미지입니다.
- **자동 백업, 원탭 복원** — 교체할 때마다 원래 디자인이 먼저 백업되며, 백업 탭에서 원탭으로 복원할 수 있습니다.
- **재시작 없이 새로고침** — 새 디자인이 아직 나타나지 않았다면 정보 탭에서 SpringBoard를 새로고침할 수 있으며, 같은 곳에서 문제 해결용 세션 로그도 확인할 수 있습니다.
- **제어 센터 위젯** — iOS 18 이상에서 제어 센터 위젯을 추가할 수 있습니다.
- **세 가지 언어** — 영어, 중국어 간체, 중국어 번체가 내장되어 있습니다. 기본값은 영어이며 정보에서 전환할 수 있습니다.
- **계정은 웹뷰 안에만** — 커뮤니티 탭 로그인은 WebView cookies에 저장되며, 네이티브 화면은 웹사이트 로그인 상태를 읽거나 표시하지 않습니다. 네이티브 계정 시스템도 없습니다.

## 스크린샷

<p align="center">
  <img src="docs/screenshots/community.jpg" alt="커뮤니티" width="22%">
  <img src="docs/screenshots/wallet.jpg" alt="지갑" width="22%">
  <img src="docs/screenshots/backups.jpg" alt="백업" width="22%">
  <img src="docs/screenshots/about.jpg" alt="정보" width="22%">
</p>

## 설치

IPA는 서명되지 않았으므로 실행하려면 먼저 서명해야 합니다.

1. [최신 GitHub Release](https://github.com/aircards-org/aircard-next/releases/latest)에서 AirCard Next IPA를 다운로드합니다(미러: aircards.org의 [설치 가이드](https://aircards.org/ko/guide/#install)).
2. 아래 두 가지 방법 중 하나로 서명해 설치합니다.
3. iOS가 요청하면 설정에서 개발자 인증서를 신뢰하고 개발자 모드를 켠 뒤, 안내에 따라 기기를 다시 시작합니다.
4. AirCard Next를 열고 시작 화면을 지나 계속 진행합니다. 각 단계의 자세한 설명은 [설치 가이드](https://aircards.org/ko/guide/)를 참고하세요.

**방법 1: Xcode로 직접 서명하기**

Xcode에 Apple ID로 로그인하고 iPhone을 연결한 뒤, Window → Devices and Simulators에서 IPA에 서명해 설치합니다. iPhone을 선택하고 Installed Apps 아래에 IPA를 추가하세요.

**방법 2: 사이드로딩 도구**

[SideStore](https://sidestore.io/), [AltStore](https://altstore.io/) 또는 [Sideloadly](https://sideloadly.io/)로 IPA를 사이드로딩합니다. 선택한 방법에 따라 처음 사이드로딩을 설정할 때 컴퓨터가 한 번 필요할 수 있습니다.

공식 AltStore/SideStore 소스를 추가하면 IPA를 수동으로 다운로드하지 않고 원탭으로 설치하고 업데이트할 수 있습니다:

```
https://raw.githubusercontent.com/aircards-org/aircard-next/main/apps.json
```

- AltStore: `altstore://source?url=https://raw.githubusercontent.com/aircards-org/aircard-next/main/apps.json`
- SideStore: `sidestore://source?url=https://raw.githubusercontent.com/aircards-org/aircard-next/main/apps.json`

> 무료 Apple ID에서는 사이드로딩한 앱이 7일 후 만료되며, 동시에 활성화할 수 있는 사이드로딩 앱은 최대 3개입니다. 앱을 삭제하지 말고 만료 전에 서명을 갱신하세요.

## 사용 방법

1. **커뮤니티** 탭에서 aircards.org의 마음에 드는 카드 디자인을 고릅니다.
2. 다운로드한 뒤 **적용**을 선택하거나, 대신 사진에 저장합니다.
3. 바꾸고 싶은 Wallet 카드를 선택하고 교체를 확정합니다. 쓰기 전에 원래 디자인이 자동으로 백업됩니다.
4. 새 디자인이 Wallet에 아직 나타나지 않았다면 정보 탭에서 **SpringBoard 새로고침**을 사용한 뒤 Wallet을 다시 여세요.
5. 변경을 되돌리려면 **백업** 탭을 열어 원래 디자인을 원탭으로 복원합니다.

**Wallet** 탭에서 시작해 카드를 스캔하고 사진의 이미지로 디자인을 교체할 수도 있습니다.

## 커뮤니티

- 🌐 [aircards.org](https://aircards.org/) — 카드 디자인을 둘러보고 다운로드하거나, 자신의 디자인을 공유하세요.
- 💬 [Discord](https://discord.gg/tUfT4CRJmH) — 질문하고 도움을 받으며 앱 업데이트를 확인하세요.

## 소스에서 빌드하기

소스에서 빌드하려면 Xcode와 [XcodeGen](https://github.com/yonaskolb/XcodeGen)이 필요합니다. Xcode 프로젝트는 `project.yml`에서 생성됩니다.

```bash
brew install xcodegen
xcodegen generate
open AirCardNext.xcodeproj
```

Xcode에서 `AirCardNext` 스킴을 선택하세요. 또는 명령줄에서 서명되지 않은 Release 구성을 빌드할 수도 있습니다.

```bash
xcodebuild build \
  -project AirCardNext.xcodeproj \
  -scheme AirCardNext \
  -configuration Release \
  -sdk iphoneos \
  CODE_SIGNING_ALLOWED=NO
```

앱 구성 방식은 [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)를, CI·테스트·서명 관련 사항은 [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md)를 참고하세요.

## 알려진 제한 사항

- **iOS 업데이트** — 시스템 업데이트로 인해 기반 방식이 따라잡을 때까지 카드 디자인 교체가 동작하지 않을 수 있습니다. iOS를 업데이트하기 전에 원래 디자인으로 복원하는 것을 고려하세요.
- **Apple 동기화** — Wallet 동기화나 카드 재추가 시 교체한 디자인이 은행 디자인으로 덮어씌워질 수 있습니다. 이후 다시 적용하세요.
- **무료 Apple ID** — 사이드로딩 서명은 7일 후 만료되며, 동시에 활성화할 수 있는 사이드로딩 앱은 최대 3개입니다.
- **웹뷰의 Apple Pay** — 커뮤니티 탭의 웹뷰 안에서는 Apple Pay를 사용할 수 없을 수 있어, 결제 시 카드를 직접 입력하는 방식으로 대체됩니다.
- **위젯** — 제어 센터 위젯은 iOS 18 이상과 올바른 서명이 필요합니다. iOS 16–17에서는 사용할 수 없습니다.
- **로그인 cookies** — 커뮤니티 로그인은 WebView cookies에 저장되므로, 앱 데이터를 지우거나 앱을 다시 설치하면 웹사이트에서 로그아웃됩니다.

## 크레딧

AirCard Next의 Wallet, 백업, 정보 기능은 huami1314의 Facet v0.2.3을 기반으로 하며, GPL-3.0에 따라 최소한의 수정을 거쳐 사용했습니다. 카드 디자인 교체는 커뮤니티가 발견한 hotd0g 방식에 의존합니다. 감사합니다.

Facet: [github.com/huami1314/Facet](https://github.com/huami1314/Facet) · 전체 서드파티 고지: [NOTICE.md](NOTICE.md)

## 라이선스

AirCard Next는 GNU General Public License v3.0(GPL-3.0)에 따라 라이선스가 부여됩니다. 라이선스 전문은 [LICENSE](LICENSE)를, 서드파티 고지는 [NOTICE.md](NOTICE.md)를 참고하세요.

## 면책 조항

AirCard Next는 Apple과 관련이 없습니다. AirCard Next는 Mak5er의 이전 AirCard 앱과도 관련이 없습니다.

AirCard Next는 기기에 표시되는 카드 디자인을 바꿀 뿐, 카드 계좌나 결제 방식을 바꾸지 않습니다. 시스템 파일 수정에는 위험이 따릅니다. **먼저 기기를 백업하고, 본인 책임하에 진행하세요.** 일부 변경에는 앱 강제 종료, 리스프링 또는 기기 재시작이 필요할 수 있습니다.

이 소프트웨어는 GPL-3.0 조건에 따라 어떠한 보증도 없이 있는 그대로 제공됩니다.

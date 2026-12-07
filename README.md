# DroidQR

안드로이드 폰 화면을 맥에 띄우고 **맥 키보드로 그대로 입력**하는 앱입니다.
`adb` + `scrcpy` 무선 디버깅을 **QR 한 번 스캔**으로 끝내고, 그다음부터는 버튼 하나로 연결합니다.

- macOS 13 이상 · SwiftUI + AppKit · Universal (arm64 / x86_64)
- **맥에 설치할 것 없음** — `adb`, `scrcpy`, `scrcpy-server` 가 앱 안에 들어 있습니다
- 외부 라이브러리 없음 (번들 도구는 [scrcpy 공식 정적 빌드](https://github.com/Genymobile/scrcpy/releases) 사용)

```
폰: 개발자 옵션 → 무선 디버깅 → "QR 코드로 기기 페어링"
맥: DroidQR → QR 페어링 → QR을 폰에 비춤
    → 앱이 mDNS(_adb-tls-pairing._tcp)로 폰을 찾아 adb pair 자동 실행
    → 끝나면 adb connect 까지 자동
다음부터: 연결 → 미러링 시작  (scrcpy --keyboard=uhid 또는 sdk)
```

## 설치

1. `DroidQR-v1.1.0.dmg` 를 열고 `DroidQR.app` 을 「응용 프로그램」으로 옮깁니다.
2. ad-hoc 서명이라 처음 열 때 Gatekeeper 가 한 번 묻습니다 — 앱을 **오른쪽 클릭 → 「열기」**.
   (계속 막히면 터미널에서 `xattr -dr com.apple.quarantine /Applications/DroidQR.app` 한 번)
3. 끝입니다. 터미널도, Homebrew 도 필요 없습니다.

## v1.1.0 에서 달라진 점

1. **도구 내장** — `adb` · `scrcpy` · `scrcpy-server` · 라이선스 고지를 `DroidQR.app/Contents/Resources/tools` 에 넣었습니다.
   scrcpy 공식 macOS 정적 빌드를 쓰므로 `/opt/homebrew` 같은 외부 경로 의존성이 **0건**입니다.
   `ToolDiscovery` 는 번들 도구를 1순위, 시스템 설치분(Homebrew·SDK)은 폴백으로 봅니다.
   `scrcpy` 는 arm64·x86_64 두 슬라이스를 `lipo` 로 합쳐 유니버설로 넣고, 합치지 못한 러너에서는
   `scrcpy-arm64` / `scrcpy-x86_64` 로 나눠 넣습니다(앱이 실행 아키텍처에 맞는 파일을 고릅니다).
2. **키보드 방식 전환** — 연결 옵션에서 `UHID (Shift+Space 한/영)` ↔ `SDK (안정 호환)` 을 고릅니다.
   HyperOS 실기기에서 UHID 중 글자 입력이 멈추던 문제를 SDK 로 우회할 수 있습니다.
   선택은 저장되고 `--keyboard=uhid` / `--keyboard=sdk` 로 그대로 전달됩니다.
3. **포트가 바뀌어도 다시 붙기** — `offline` 으로 남은 무선 기기를 `adb disconnect` 로 정리하고,
   `_adb-tls-connect._tcp` mDNS 가 알려 준 새 포트로 자동 재연결합니다.
   (`34887` → `45337` 처럼 바뀐 뒤 `ERROR: Server connection failed` 가 나던 문제)
4. **일반인용 「처음 설정」** — 맥 설치 단계를 없애고 폰 설정만 12단계로 정리했습니다.
   기종(삼성 갤럭시 / 샤오미·포코 / 기타)을 고르면 실제 메뉴 이름이 바뀝니다
   (`빌드번호` ↔ `OS 버전`, `설정 › 추가 설정 › 개발자 옵션`, Wi-Fi `기기 MAC 사용` 등).
   연결된 기기 모델명으로 기종을 자동으로 짐작합니다.

## 왜 QR인가

Android 11+ 의 무선 디버깅은 처음 한 번 페어링이 필요하고, 그 페어링 화면에는
IP·포트와 6자리 코드가 **다른 화면에** 흩어져 나옵니다. DroidQR은 Android Studio와
같은 방식으로 그 과정을 QR 한 장으로 줄입니다.

1. 앱이 일회용 서비스 이름과 비밀번호를 만들고 `WIFI:T:ADB;S:<이름>;P:<비밀번호>;;`
   페이로드를 `CIQRCodeGenerator` 로 그립니다.
2. 폰이 QR을 읽으면 `_adb-tls-pairing._tcp` mDNS 서비스를 광고합니다.
3. 앱이 `NetServiceBrowser`(Bonjour)와 `adb mdns services` 두 경로로 그 서비스를 찾아
   `adb pair IP:PORT 비밀번호` 를 실행합니다.
4. 이어서 `_adb-tls-connect._tcp` 로 `adb connect` 까지 마칩니다.

QR이 안 되는 네트워크(공유기 AP 격리 등)를 위해 **IP·포트·6자리 코드 직접 입력** 탭을 함께 둡니다.

## 연결 · 미러링

- `adb devices -l` 을 3초마다 읽어 USB·무선 기기를 함께 보여 줍니다.
- 끊긴(`offline`) 무선 기기는 목록에서 지우고, mDNS 연결 서비스로 새 포트를 찾아 다시 붙입니다.
- 미러링은 고른 키보드 방식으로 `scrcpy` 를 띄웁니다. UHID 는 폰이 실제 물리 키보드로 인식하는
  방식이라 **폰의 한글 입력기(Gboard·삼성 키보드)에서 한/영 전환이 그대로 됩니다**(Shift+Space).
- 옵션 토글: 폰 화면 끄고 미러링(`--turn-screen-off`), 항상 위(`--always-on-top`),
  화면 꺼짐 방지(`--stay-awake`), 무선 자동 연결.

## 어디서나 도는 설치

1. 앱 번들 `Contents/Resources/tools` (adb 우선, scrcpy 는 실행 아키텍처에 맞는 파일)
2. 로그인 셸(`/bin/zsh -lc`)의 `PATH`
3. `/opt/homebrew/bin`, `/usr/local/bin`, `/opt/local/bin`
4. `~/Library/Android/sdk/platform-tools`, `~/Android/sdk/platform-tools`, Android Studio 번들

번들 도구를 찾으면 로그인 셸을 띄우지 않습니다(첫 실행이 빠르고 조용합니다).

## 처음 설정 안내

앱의 「처음 설정」이 폰에서 눌러야 할 곳을 ①~⑫ 번호로 정리합니다. 기종별로 문구가 다릅니다.

- ①② 개발자 옵션 (삼성 `빌드번호`, 샤오미 `OS 버전` 7번 탭)
- ③ USB 디버깅 → ④ USB 디버깅(보안 설정) → ⑤ 무선 디버깅
- ⑥⑦ 무선 디버깅이 자꾸 꺼질 때 (Wi-Fi `기기 MAC 사용`, 절전 끄기)
- ⑧⑨ 빠른 설정에 「무선 디버깅」 타일 달기
- ⑩ QR 코드로 기기 페어링
- ⑪⑫ 한국어 키보드 · Shift+Space 한/영 (안 되면 SDK 방식)

## 빌드

```bash
# 맥에서
swift test
bash build/ci_macos.sh          # dist/DroidQR.app, .zip, .dmg, dist/shots/*.png
```

GitHub Actions(`.github/workflows/build-macos.yml`, macos-latest)에서도 같은 스크립트로
테스트 · 앱 조립 · 도구 내장 · 서명(ad-hoc) · 자체 점검 · 화면 캡처 · DMG 를 만듭니다.

### 자체 점검

- `--version` : 버전 출력
- `--selftest` : QR 페이로드·adb/mDNS 파싱·scrcpy 인자·기종별 안내문·포트 복구 규칙·QR 렌더링,
  그리고 **번들에 넣은 adb·scrcpy·scrcpy-server 가 실제로 실행되는지** 검사
  (`SELFTEST OK`)
- `--render-shots <폴더>` : 연결 / QR 페어링 / 처음 설정(삼성·샤오미) 화면을 PNG 로 그리고,
  실제 QR 이미지를 남깁니다 (`SHOTS OK`)
- `--smoke` : 창을 실제로 띄워 본다 (`SMOKE OK`)

빌드 스크립트는 `otool -L` 로 번들 도구의 의존성을 검사해 `/opt/homebrew`·`/usr/local`·`/Users`
경로가 하나라도 남으면 실패합니다. 또한 공백·한글이 들어간 다른 폴더로 앱을 복사해
`--selftest` 를 다시 돌려, 설치 위치와 무관하게 내장 도구를 찾는지 확인합니다.

## 파일

```
Sources/DroidQRCore/     로직 (QR 페이로드, adb/mDNS 파싱, 도구 경로, 번들 도구, 포트 복구, scrcpy 인자, 안내문)
Sources/DroidQR/         앱 (SwiftUI 화면, AppModel, Bonjour, adb 실행)
Tests/DroidQRCoreTests/  단위 테스트
Resources/LICENSES.txt   오픈소스 고지 전체 목차 (adb · scrcpy · FFmpeg · libusb · dav1d · SDL 3 · zlib)
Resources/SOURCES.txt    제3자 버전·공식 소스 URL·SHA256·빌드 설정·3년 소스 제공 안내
                         (같은 폴더의 NOTICE-adb.txt · LICENSE-*.txt 도 배포본에 함께 들어갑니다)
build/ci_macos.sh        macOS 빌드·도구 내장·점검·패키징
build/make_icon.py       앱 아이콘 (1024px) 생성
```

## 개인정보

앱은 폰의 화면·연락처·파일을 저장하거나 보내지 않습니다. 로컬 네트워크에서 mDNS 로
폰을 찾고 `adb`·`scrcpy` 를 실행할 뿐이며, 설정값(토글·키보드 방식·기종·마지막 기기)만 이 맥의
`UserDefaults` 에 저장합니다. 미러링 로그는 `~/Library/Logs/DroidQR/scrcpy.log` 에 남습니다.

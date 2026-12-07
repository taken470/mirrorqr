# DroidQR

안드로이드 폰 화면을 맥에 띄우고 **맥 키보드로 그대로 입력**하는 앱입니다.
`adb` + `scrcpy` 무선 디버깅을 **QR 한 번 스캔**으로 끝내고, 그다음부터는 버튼 하나로 연결합니다.

- macOS 13 이상 · SwiftUI + AppKit · Universal (arm64 / x86_64)
- 외부 라이브러리 없음 (`adb`, `scrcpy` 는 Homebrew로 설치)

```
폰: 개발자 옵션 → 무선 디버깅 → "QR 코드로 기기 페어링"
맥: DroidQR → QR 페어링 → QR을 폰에 비춤
    → 앱이 mDNS(_adb-tls-pairing._tcp)로 폰을 찾아 adb pair 자동 실행
    → 끝나면 adb connect 까지 자동
다음부터: 연결 → 미러링 시작  (scrcpy --keyboard=uhid)
```

## 설치

1. `DroidQR-v1.0.0.dmg` 를 열고 `DroidQR.app` 을 「응용 프로그램」으로 옮깁니다.
2. ad-hoc 서명이라 처음 열 때 Gatekeeper 가 한 번 묻습니다 — 오른쪽 클릭 → 「열기」.
3. `brew install scrcpy android-platform-tools` (앱 안 「처음 설정」에서 복사/터미널 설치 가능)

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
- 재부팅으로 무선 포트가 바뀌어도 `adb mdns services` 의 연결 서비스로 다시 `adb connect` 합니다.
- 미러링은 `scrcpy --keyboard=uhid` 로 띄웁니다. UHID 는 폰이 실제 물리 키보드로 인식하는
  방식이라 **폰의 한글 입력기(Gboard·삼성 키보드)에서 한/영 전환이 그대로 됩니다**(Shift+Space).
- 옵션 토글: 폰 화면 끄고 미러링(`--turn-screen-off`), 항상 위(`--always-on-top`),
  화면 꺼짐 방지(`--stay-awake`).

## 어디서나 도는 설치

특정 맥 경로에 묶이지 않도록 도구를 다음 순서로 찾습니다.

1. 로그인 셸(`/bin/zsh -lc`)의 `PATH`
2. `/opt/homebrew/bin` (애플 실리콘), `/usr/local/bin` (인텔), `/opt/local/bin` (MacPorts)
3. `~/Library/Android/sdk/platform-tools`, `~/Android/sdk/platform-tools`, Android Studio 번들

없으면 앱 안에서 `brew install scrcpy android-platform-tools` 를 복사하거나,
「터미널로 설치」로 설치 스크립트를 실행합니다(Homebrew 가 없으면 Homebrew 부터).

## 처음 설정 안내

앱의 「처음 설정」 화면이 폰에서 눌러야 할 곳을 ①~⑭ 번호로 정리합니다.

- ① 빌드번호 7번 탭 → ② 개발자 옵션
- ③ USB 디버깅 → ④ USB 디버깅(보안 설정) → ⑤ 무선 디버깅
- ⑥⑦⑧ 빠른 설정에 「무선 디버깅」 타일 달기 (알림 패널에서 원터치 온/오프)
- ⑨ QR 코드로 기기 페어링
- ⑩⑪ 한국어 키보드 · Shift+Space 한/영
- ⑫⑬⑭ 맥에 Homebrew 로 adb · scrcpy 설치

## 빌드

```bash
# 맥에서
swift test
bash build/ci_macos.sh          # dist/DroidQR.app, .zip, .dmg, dist/shots/*.png
```

GitHub Actions(`.github/workflows/build-macos.yml`, macos-latest)에서도 같은 스크립트로
테스트 · 앱 조립 · 서명(ad-hoc) · 자체 점검 · 화면 캡처 · DMG 를 만듭니다.

### 자체 점검

- `--version` : 버전 출력
- `--selftest` : QR 페이로드·adb/mDNS 출력 파싱·scrcpy 인자·안내문 번호·QR 렌더링 검사
  (`SELFTEST OK`)
- `--render-shots <폴더>` : 연결 / QR 페어링 / 처음 설정 화면을 PNG 로 그리고,
  실제 QR 이미지를 남깁니다 (`SHOTS OK`)
- `--smoke` : 창을 실제로 띄워 본다 (`SMOKE OK`)

## 파일

```
Sources/DroidQRCore/     로직 (QR 페이로드, adb/mDNS 파싱, 도구 경로, scrcpy 인자, 안내문)
Sources/DroidQR/         앱 (SwiftUI 화면, AppModel, Bonjour, adb 실행)
Tests/DroidQRCoreTests/  단위 테스트
build/ci_macos.sh        macOS 빌드·점검·패키징
build/make_icon.py       앱 아이콘 (1024px) 생성
```

## 개인정보

앱은 폰의 화면·연락처·파일을 저장하거나 보내지 않습니다. 로컬 네트워크에서 mDNS 로
폰을 찾고 `adb`·`scrcpy` 를 실행할 뿐이며, 설정값(토글·마지막 기기)만 이 맥의
`UserDefaults` 에 저장합니다. 미러링 로그는 `~/Library/Logs/DroidQR/scrcpy.log` 에 남습니다.

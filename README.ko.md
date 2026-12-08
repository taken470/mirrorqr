# MirrorQR

**안드로이드를 위한 macOS 아이폰 미러링 — 터미널 없이, 네이티브 SwiftUI, QR 무선 연결**

[![플랫폼](https://img.shields.io/badge/platform-macOS%2013%2B-black)](https://www.apple.com/macos/)
[![Swift](https://img.shields.io/badge/Swift-5.9-orange)](https://swift.org)
[![UI](https://img.shields.io/badge/UI-SwiftUI%20%2B%20AppKit-blue)](https://developer.apple.com/swiftui/)
[![라이선스](https://img.shields.io/badge/license-MIT-green)](LICENSE)
[![업데이트 내역](https://img.shields.io/badge/업데이트_내역-v1.2.8-lightgrey)](CHANGELOG.ko.md)
[![자주 묻는 질문](https://img.shields.io/badge/FAQ-설정%20%C2%B7%20마우스%20%C2%B7%20글자-blue)](FAQ.ko.md)
[![English](https://img.shields.io/badge/README-English-blue)](README.md)

안드로이드 폰 화면을 맥에 띄우고 **맥 키보드로 그대로 입력**하는 앱입니다. macOS 세쿼이아의
아이폰 미러링과 같은 경험을 안드로이드에서 하도록 만들었습니다. 무선 디버깅은 **QR 한 장**으로
끝나고, 그다음부터는 버튼 하나입니다. 터미널도, Homebrew 도, 외울 `adb` 명령도 없습니다.

<img src="docs/MirrorQR-demo.gif" width="820" alt="MirrorQR demo">

> **안 되는 게 있나요?** 제조사별 설정 경로와 해결 순서 — 마우스·키보드가 안 될 때, 글자만 안
> 들어갈 때, `protocol fault`, 검은 화면 — 를 **[FAQ.ko.md](FAQ.ko.md)** 에 모았습니다
> (English: **[FAQ.md](FAQ.md)**). 같은 답이 앱 안 *처음 설정* → *자주 묻는 질문*에도 있습니다.

> [!CAUTION]
> **글자가 안 쳐질 때는 맥 입력기를 `ABC`(영문)으로 전환하세요. 한/영 전환은 미러링 창 안에서
> `Shift+Space`를 누르면 됩니다.**
> 맥 입력기가 한글(비ASCII) 상태이면 macOS 가 글쇠를 IME 조합으로 붙잡아 `scrcpy` 로 전달하지
> 않습니다. 숫자·괄호는 들어가는데 글자만 안 들어가는 증상이 정확히 이 경우입니다. MirrorQR 는
> 미러링 창을 쓰는 동안 맥 입력기를 `ABC`로 스스로 바꾸고, 창에서 나가면 원래 한글 입력기로
> 되돌립니다(연결 옵션 → *맥 입력기 자동 영문(ABC) 전환*).

![연결 화면](docs/screenshot-ko.png)

## 1.2.8 에서 달라진 것

- **막힌 입력을 화면에서 바로 알려 줍니다** — scrcpy 기록에
  `… to have the INJECT_EVENTS permission` / *Make sure you have enabled "USB debugging (Security
  Settings)"* 가 잡히면 「연결」 화면 위에 주황색 배너 — *마우스·키보드가 막혔습니다
  (샤오미/POCO)* — 를 띄우고, 폰에서 갈 정확한 경로와 안내로 가는 버튼을 보여 줍니다. 재부팅 뒤
  스위치가 저절로 꺼지는 포코·샤오미 경우까지 함께 알려 줍니다.
- **앱 안 자주 묻는 질문** — 「처음 설정」 끝에 열한 가지 접이식 답: 삼성·샤오미·픽셀 설정 경로,
  그리고 키보드 문의를 한 제목 아래 세 갈래로 — 마우스·키보드가 둘 다 안 될 때(INJECT_EVENTS +
  재부팅, 재부팅 뒤 스위치 재확인), 글자만 안 칠 때(ABC + Shift+Space), 잘 되다가 갑자기 안 될 때
  (다른 앱·Caps Lock으로 맥 입력기가 한글로) — `protocol fault`, 검은 DRM 화면, 화면 끄기 단축키,
  파일 전송, 작은 창 화질.
- **FAQ.md · FAQ.ko.md** — 같은 답을 저장소에 더 길게 정리하고 두 README 에서 바로 열리게 했습니다.

## 1.2.7 에서 달라진 것

- **업데이트가 남긴 adb 를 걷어냅니다** — 앱 안 업데이트를 여러 번 하면 백그라운드에 예전
  `adb` 데몬이 남고, 그 상태에서는 QR·직접 입력 모두 `adb pair` 가 0초 만에
  `protocol fault (couldn't read status message): Undefined error: 0` 으로 끊겼습니다. 이제 그
  오류에는 앱이 **adb 를 스스로 다시 시작**하고(`kill-server` → 0.5초 → `start-server`)
  **한 번 더** 페어링하며, 과정을 「최근 기록」에 남깁니다.
- **adb 재시작 버튼** — 사이드바 *맥 도구* 에 생긴 버튼으로 데몬을 내렸다 다시 띄우고 폰을
  다시 찾습니다.
- **0.4초의 여유** — Bonjour·mDNS 가 페어링 서비스를 찾아도 곧바로 부르지 않고 잠깐 기다린
  뒤 한 번만 페어링합니다(같은 주소 중복 예약 없음). *페어링이 중간에 끊겼어요* 안내가
  **adb 재시작** 과 USB 한 번 연결을 알려 줍니다.

## 1.2.6 에서 달라진 것

- **맞는 QR 에만 페어링** — 같은 와이파이에 남아 있는 다른 페어링 서비스(예전 QR, 「페어링 코드로
  기기 페어링」 세션, 다른 앱)를 먼저 붙잡아 *비밀번호가 맞지 않아요* 로 끝나는 일이 없어졌습니다.
  화면의 QR 이름과 같은 mDNS 서비스에만 페어링하고, 나머지는 기록에 한 번만 남깁니다.
- **읽히는 기록** — 15초마다 도는 `adb start-server` 점검이 adb 가 이미 돌고 있을 때 빈 줄을
  남기지 않아, 진짜 `adb pair` 오류가 「최근 기록」 에 남습니다.
- **기록 복사** — 「최근 기록」 머리말의 **복사** 버튼이 기록 전체를 **최신 줄부터** 복사합니다.

## 1.2.5 에서 달라진 것

- **연결 화면 가운데의 큰 드롭존** — 맥 파인더에서 파일을 끌어다 놓거나 *파일 고르기…* 를
  누르면 됩니다. 파일명·순번(`2 / 4`)·크기·진행률·저장 경로 `/sdcard/Download`·완료 ✓ 가 카드
  안에서 실시간으로 바뀌고, 다 보내면 **지우기** 가 나타납니다.
- **QR 페어링 경고** — QR 위의 빨간 상자(한·영)가 페어링이 되는 유일한 화면을 알려 줍니다:
  *설정 → 개발자 옵션 → 무선 디버깅 → QR 코드로 기기 페어링*. 일반 카메라 앱은 QR 을 읽기만 하고
  페어링하지 못합니다.
- **폰 화면 끄기 안내** — 「폰 화면 끄고 미러링」이 실제로 하는 일, 물리 전원 버튼을 누르면 잠금
  화면으로 넘어가는 이유, `Option(Alt)+O` / `Option(Alt)+Shift+O` 단축키, 그리고 `--stay-awake`
  는 USB 충전 중에만 효력이 있다는 점까지 적었습니다.
- **쓰는 순서에 맞춰 바뀌는 사이드바** — 첫 실행은 `처음 설정 → QR 페어링 → 연결`, 페어링·연결을
  한 번 마치면 `연결 → QR 페어링 → 처음 설정`.

모든 버전의 내역: [`CHANGELOG.ko.md`](CHANGELOG.ko.md) · [`CHANGELOG.md`](CHANGELOG.md) (English).

## 왜 MirrorQR 인가

`scrcpy` 는 훌륭하지만 macOS 에서는 터미널과 `adb`·`scrcpy` 설치를 전제로 합니다.
MirrorQR 는 그 과정 전체를 `.dmg` 하나와 QR 한 번에 담았습니다.

| | 터미널 `scrcpy` | **MirrorQR** |
|---|---|---|
| 설치 | `brew install scrcpy android-platform-tools` | `.dmg` 를 열고 「응용 프로그램」으로 옮김 |
| 첫 연결 | 무선 디버깅 켜고 IP·포트 읽어 `adb pair`, `adb connect` | QR 한 장 스캔 |
| 그다음부터 | `adb connect IP:PORT` 후 `scrcpy` | **미러링 시작** 버튼 |
| 잠들었다 깨면 포트 변경 | `Server connection failed` — 페어링 다시 | mDNS 로 새 포트를 찾아 자동 재연결 |
| 키보드가 안 먹힘 | 터미널에서 `WARN:`/`ERROR:` 를 찾아야 | 앱 화면에 경고가 뜨고, 맥 입력기를 ABC 로 자동 전환 |
| 폰 메뉴 안내 | 기억에 의존 | 기종별 14단계 (갤럭시 / 샤오미·포코 / 기타) |
| 언어 | 영어만 | macOS 시스템 언어에 따라 한국어·영어 |

## 기능

- **QR 하나, 터미널 0** — 일회용 `_adb-tls-pairing._tcp` 서비스를 광고하고 `WIFI:T:ADB;…`
  페이로드를 QR 로 그린 뒤 `adb pair` 와 `adb connect` 를 앱이 실행합니다.
- **도구 내장** — `adb`·`scrcpy`·`scrcpy-server` 가 `MirrorQR.app/Contents/Resources/tools` 안에
  들어 있습니다. 깨끗한 맥에서도 Homebrew 경로 의존성이 0건입니다.
- **맥 키보드 입력** — `--keyboard=uhid` 로 폰이 실제 키보드로 인식합니다. `Shift+Space` 한/영,
  Gboard·삼성 키보드가 그대로 동작합니다. 글자가 안 들어가는 기기에서는 `--keyboard=sdk` 로
  바꿀 수 있습니다.
- **맥 입력기 가드** — 미러링 창을 앞으로 가져오면 맥 입력기를 `ABC`로 바꾸고, 나가면 원래
  입력기로 되돌립니다. 바꾸지 못하면 빨간 배너로 안내합니다.
- **adb 충돌 정리** — Homebrew·Android Studio·다른 앱의 옛 `adb` 가 5037 포트를 잡고 있으면
  키보드까지 막힙니다. MirrorQR 가 충돌을 감지해 내장 `adb` 로 `kill-server` 후 다시 시작하고,
  **adb 정리** 버튼을 보여 줍니다.
- **scrcpy 진단 실시간 표시** — `scrcpy.log` 의 `WARN:`/`ERROR:` 줄이 파일에만 남지 않고 앱
  화면에 바로 뜹니다. 동작에 영향이 없는 아이콘 로드 줄(`Could not load disconnected icon`)은
  걸러 내고, scrcpy 가 찾는 아이콘 두 개(`scrcpy.png`·`disconnected.png`)는 앱 번들에
  함께 넣어 `SCRCPY_ICON_DIR` 로 넘깁니다.
- **파일 보내기 — 연결 화면 가운데의 큰 드롭존** — 화면 아래 한 줄이던 파일 보내기가 가운데
  빈 자리를 채우는 큰 카드가 되었습니다. 맥 파일을 끌어다 놓거나 *파일 고르기…* 를 누르면 카드
  **안에서** 파일명 · 순번(`2 / 4`) · 크기 · 진행률 막대 · 저장 경로 `/sdcard/Download` · 완료
  표시(✓)가 실시간으로 바뀝니다(다섯 개까지 보이고 나머지는 `+ n개 더`). `adb push` 로 보낸 뒤
  사진·영상·음악은 미디어 스캔까지 해 갤러리·파일 앱에 바로 뜨고, 다 보내면 초록 체크와
  **지우기** 가 나타납니다.
- **엉뚱한 곳에서 스캔할 수 없는 QR 페어링** — QR 바로 위에 한·영 진한 빨간 경고 상자를 두어
  페어링이 되는 유일한 메뉴를 알려 줍니다: *설정 → 개발자 옵션 → 무선 디버깅 → QR 코드로 기기
  페어링*. 일반 카메라 앱은 QR 을 읽기만 하고 페어링하지 못합니다.
- **폰 화면 끄고 미러링, 이제 안내까지** — 이 옵션은 시작하는 순간 폰 패널만 검게 하고 맥에는
  화면을 그대로 보냅니다. 미러링 창에서 `Option(Alt)+O`(끄기) / `Option(Alt)+Shift+O`(켜기)로
  바꾸고, 폰의 물리 전원 버튼은 잠금 화면으로 넘어가므로 쓰지 않습니다. scrcpy 5.0.1 의
  *화면 꺼짐 방지* 는 USB 충전 중에만 효력이 있습니다. [폰 화면 끄기 · 화면 꺼짐
  방지](#폰-화면-끄기--화면-꺼짐-방지) 참고.
- **쓰는 순서에 맞춰 바뀌는 사이드바** — 첫 실행은 `1. 처음 설정 → 2. QR 페어링 → 3. 연결` 로
  열리고 「처음 설정」에서 시작하며, 페어링이나 연결을 한 번 마치면 `1. 연결 → 2. QR 페어링 →
  3. 처음 설정` 으로 저절로 바뀌어 앱을 다시 켜도 유지됩니다.
- **선명한 작은 창 (HEVC · OpenGL)** — 기본값 `--video-codec=h265 --video-bit-rate=24M --render-driver=opengl`.
  폰 원본 해상도를 줄이지 않고 HEVC 24Mbps 로 받아, H.264 4:2:0 압축 노이즈(글자 테두리의
  모스키토 노이즈·링잉)를 크게 줄입니다. macOS 기본 metal 렌더러는 축소 필터링을 못 해 글자
  가로획이 빠지므로 OpenGL 밉맵(트라이리니어·LOD -1) 축소 보정으로 그립니다.
  H.265 인코더가 없는 기기나 맥에서는 **같은 설정으로 H.264 로 자동 전환**해 화면이 뜨지 않는 일이
  없습니다. 끄면 scrcpy 기본값인 8Mbps · h264 · metal 로 돌아갑니다.
- **포트 변경 복구** — `offline` 으로 남은 무선 기기를 정리하고 새 mDNS 포트로 자동 재연결합니다.
- **앱 안에서 업데이트** — **MirrorQR → 업데이트 확인…(⌘U)** 또는 사이드바 아래 같은 버튼.
  [`control.json`](control.json) 을 읽어 버전을 견주고, `.zip` 을 내려받아 `sha256` 을 검증한 뒤
  `MirrorQR.app` 을 바꿔 스스로 다시 열립니다. 실행할 때 하루 한 번 조용히 확인하고, 실패하면
  아무 말 없이 넘어갑니다. 버전별 변경 내역은 [`CHANGELOG.ko.md`](CHANGELOG.ko.md) 에, 피드 형식은
  [`docs/updates.md`](docs/updates.md) 에 있습니다.
- **영어 · 한국어 UI** — 안내 14단계, 메뉴, 알림, 오류 문구까지 macOS 시스템 언어를 따릅니다.
- **개인정보** — 화면·연락처·파일을 저장하거나 보내지 않습니다. 설정값만 `UserDefaults` 에,
  미러링 기록은 `~/Library/Logs/MirrorQR/scrcpy.log` 에 남습니다.

## 설치

1. Releases 에서 `MirrorQR-v1.2.7.dmg` 를 받아 **MirrorQR.app** 을 **Applications** 로 옮깁니다.
2. ad-hoc 서명이라 처음 한 번 Gatekeeper 가 묻습니다 — 앱을 **오른쪽 클릭 → 「열기」**.
   그래도 막히면:
   ```bash
   xattr -dr com.apple.quarantine /Applications/MirrorQR.app
   ```
3. 끝입니다. 터미널도 Homebrew 도 필요 없습니다.

macOS 13 Ventura 이상(애플 실리콘·인텔 유니버설), 무선 디버깅은 Android 11 이상에서 됩니다.

## 3단계 연결

```
폰: 설정 → 개발자 옵션 → 무선 디버깅 → "QR 코드로 기기 페어링"
맥: MirrorQR → QR 페어링  (QR 이 바로 뜹니다)
    → 앱이 mDNS 로 폰을 찾아 adb pair 를 대신 실행
    → 이어서 새 포트로 adb connect 까지 자동
다음부터: 연결 → 미러링 시작
```

- **처음 한 번만**: 개발자 옵션(「빌드번호」·「OS 버전」 7번 탭)을 켜고 **USB 디버깅**,
  **USB 디버깅(보안 설정)**(샤오미·포코 키보드 입력에 필요), **무선 디버깅**을 켭니다. 앱의
  **처음 설정** 화면이 기종에 맞는 실제 메뉴 이름으로 14단계를 정리해 줍니다.
- QR 이 안 되는 네트워크(공유기 AP 격리)라면 **IP · 코드** 탭에서 「페어링 코드로 기기 페어링」에
  보이는 IP·포트·6자리 코드를 직접 적습니다.

## 폰 화면 끄기 · 화면 꺼짐 방지

**연결 옵션** 의 두 스위치는 비슷해 보이지만 하는 일이 다릅니다.

| 스위치 | 실제로 하는 일 |
|---|---|
| **폰 화면 끄고 미러링** (`--turn-screen-off`) | 미러링을 시작하는 순간 폰 패널만 꺼지고, 맥 창에는 화면이 그대로 나옵니다. 터치·키보드는 미러링 창에서 그대로 동작합니다. |
| **화면 꺼짐 방지** (`--stay-awake`) | 안드로이드에 화면 잠금을 막아 달라고 요청합니다. scrcpy 5.0.1 은 **USB 충전 중일 때만** 이 요청을 지키고, 무선(TCP/IP) 연결에서는 효력이 없습니다. |

- 폰 화면은 미러링 창에서 켜고 끕니다: **Option(Alt)+O** 끄기, **Option(Alt)+Shift+O** 다시 켜기.
- 폰의 **물리 전원 버튼** 은 쓰지 마세요. 안드로이드가 잠금 화면으로 넘어가 미러링 창도 검게
  됩니다. 그때는 창에서 `Option+Shift+O` 를 누르면 화면이 돌아옵니다.
- 미러링 중에 스위치를 바꾸면 「닫기」 뒤 **미러링 시작** 을 다시 눌러야 적용됩니다.
- 폰 화면이 꺼져 있어도 폰을 만질 필요가 없습니다. 오래 두고 쓸 때는 USB 에 꽂아 두면 *화면 꺼짐
  방지* 가 제 역할을 합니다.

## 키보드 · 입력기

| 증상 | 원인 | 해결 |
|---|---|---|
| 숫자와 `[]` 는 들어가는데 글자만 안 들어감 | 맥 입력기가 한글(IME 조합이 글쇠를 붙잡음) | 맥 입력기를 `ABC` 로 바꾸고, **미러링 창 안에서** `Shift+Space` |
| 아무것도 안 들어감 | 폰의 *USB 디버깅(보안 설정)* 꺼짐, 또는 옛 `adb` 가 5037 포트 점유 | 해당 항목 켜기 / **adb 정리** |
| 한/영이 안 바뀜 | Gboard 물리 키보드 단축키가 다름 | Gboard → 설정 → 물리 키보드 → *입력 언어 전환* 을 `Shift+Space` 또는 `Ctrl+Space` |
| 마우스는 되는데 키보드만 안 됨 | HyperOS 권한 모니터링 | 개발자 옵션 맨 아래 → *권한 모니터링 사용 안 함* |
| 창이 열렸다 바로 닫힘 | 앱의 **scrcpy 경고 · 오류** 카드 확인 | `WARN:`/`ERROR:` 줄이 원인을 그대로 알려 줍니다 |

**맥 입력기 자동 영문(ABC) 전환**은 기본으로 켜져 있습니다. 미러링 창을 클릭하면 ASCII 입력
소스로 바꾸고, 다른 맥 앱으로 넘어가면 쓰고 있던 한글 입력기로 되돌립니다.

## 문제 해결

**샤오미 · 포코 (HyperOS)**
- *USB 디버깅(보안 설정)* 을 켜고 확인 창 3번을 끝까지 수락합니다.
- 개발자 옵션 맨 아래의 *권한 모니터링 사용 안 함* 을 체크합니다.
- Wi-Fi 를 *기기 MAC 사용*(무작위 아님)으로 바꾸고 절전을 끕니다. 그러지 않으면 무선 디버깅이
  스스로 꺼지고 포트가 바뀝니다.

**삼성 갤럭시**
- *USB 디버깅(보안 설정)* 은 대개 없으니 건너뜁니다.
- 설정 → 연결 → Wi-Fi → *MAC 주소 유형* → *휴대전화 MAC*.

**모든 기기**
- 폰과 맥이 같은 와이파이에 있어야 하고, 기기 간 통신 차단(AP 격리)·VPN 이 켜져 있으면 mDNS 가
  끊깁니다.
- 잠들었다 깨서 주소가 바뀌면 **새로고침**을 누르세요. 새 포트를 자동으로 찾습니다.

## 업데이트

- **앱 안에서** — **MirrorQR → 업데이트 확인…(⌘U)** 또는 사이드바 아래 같은 버튼: [`control.json`](control.json)
  을 읽어 버전을 견주고, `.zip` 을 내려받아 `sha256` 을 검증한 뒤 `MirrorQR.app` 을 바꿔 스스로 다시
  엽니다. 실행할 때 하루 한 번 조용히 확인하고, 실패하면 아무 말 없이 넘어갑니다. 피드 형식은
  [`docs/updates.md`](docs/updates.md).
- **버전별 변경 내역** — [`CHANGELOG.ko.md`](CHANGELOG.ko.md) (한국어) · [`CHANGELOG.md`](CHANGELOG.md)
  (English). 릴리스 페이지에도 같은 내역이 있습니다.

## 개인정보

MirrorQR 는 화면·연락처·파일을 저장하거나 업로드하지 않습니다. 로컬 네트워크에서 mDNS 로 폰을
찾고, 앱에 들어 있는 `adb`·`scrcpy` 를 실행할 뿐입니다. 설정값(토글·키보드 방식·기종·마지막
기기)은 `kr.yeonhwa.mirrorqr` 도메인의 `UserDefaults` 에, 미러링 기록은
`~/Library/Logs/MirrorQR/scrcpy.log` 에 남습니다. 어디로도 보내지 않습니다. 맥 입력기 확인
(`TISCopyCurrentKeyboardInputSource`)은 읽기 전용 시스템 API 라 별도 권한이 필요 없습니다.

## 소스에서 빌드

```bash
git clone https://github.com/taken470/mirrorqr.git && cd mirrorqr
swift test                 # 단위 테스트 30여 개 (핵심 로직·진단·다국어)
bash build/ci_macos.sh     # dist/MirrorQR.app, .zip, .dmg, dist/shots/{en,ko}/*.png
```

같은 스크립트가 GitHub Actions(`.github/workflows/build-macos.yml`, `macos-latest`)에서도 돕니다:
단위 테스트, 유니버설 릴리스 빌드, 도구 내장, ad-hoc 서명, `--selftest`, 영어·한국어
`--render-shots`, `--smoke` 실행, DMG 생성, `hdiutil verify`, 그리고 실제 DMG 를 붙여 제3자 고지
문서 8종이 모두 들어 있는지 확인합니다.

### 자체 점검

- `--version` — 버전 출력
- `--selftest` — QR 페이로드, adb/mDNS 파싱, scrcpy 인자, **두 언어**의 안내 14단계, 포트 복구,
  adb 충돌 감지, scrcpy 로그 파싱, 설정 이전, 입력기 전환·복원 상태 기계, 업데이트 피드
  (`UpdateFeed`·`UpdateVersion`·`sha256` 불일치 거부)와 메뉴의 「업데이트 확인…」, 그리고 번들
  `adb`·`scrcpy`·`scrcpy-server`·아이콘이 실제로 실행·적재되는지 검사 (`SELFTEST OK`)
- `--render-shots <폴더>` — 모든 화면을 영어·한국어로, 그리고 입력기 경고·scrcpy 경고·adb 충돌
  화면까지 그립니다 (`SHOTS OK`)
- `--smoke` — 실제 창을 띄워 봅니다 (`SMOKE OK`)
- `--lang en|ko` — 화면 언어를 강제합니다

## 구성

```
Sources/MirrorQRCore/    로직: QR 페이로드, adb/mDNS 파싱, 도구 경로, 포트 복구,
                         scrcpy 옵션, adb 충돌, scrcpy 로그, 입력기 규칙,
                         다국어(L10n), 안내 14단계, 업데이트 피드(UpdateFeed·UpdateDigest)
Sources/MirrorQR/        앱: SwiftUI 화면, AppModel, Bonjour, adb 실행,
                         InputSourceMonitor/Guard (Carbon TIS), Updater, MainMenu
Tests/MirrorQRCoreTests/ 단위 테스트
Resources/               LICENSES.txt · SOURCES.txt · NOTICE-adb.txt · LICENSE-*.txt ·
                         AppIcon.png · scrcpy.png · disconnected.png
build/ci_macos.sh        macOS 빌드·도구 내장·점검·패키징
control.json             앱이 읽는 업데이트 피드 (docs/updates.md)
CHANGELOG.ko.md          버전별 업데이트 내역 (한국어 · CHANGELOG.md English)
build/make_icon.py       앱 아이콘 생성 (Pillow)
build/make_scrcpy_icons.py  scrcpy 창 아이콘·끊김 아이콘 생성
docs/                    MirrorQR-demo.gif · screenshot-en/ko.png · updates.md · update-v1.2.7-*.png
```

## 제3자 소프트웨어

MirrorQR 에는 수정하지 않은 공식 배포본이 들어 있습니다.

- [scrcpy](https://github.com/Genymobile/scrcpy) 5.0.1 (+ `scrcpy-server`) — Apache License 2.0
- adb — Android SDK Platform-Tools 37.0.1 — Apache License 2.0
- 그 안에 정적으로 링크된 라이브러리: FFmpeg 9.0.2 (LGPL-2.1+), libusb 1.0.30 (LGPL-2.1+),
  dav1d 1.5.4 (BSD-2-Clause), SDL 3.4.18 (zlib), zlib (zlib)

고지 전문·정확한 버전·SHA-256·3년 소스 제공 안내는
[`Resources/LICENSES.txt`](Resources/LICENSES.txt) 와 [`Resources/SOURCES.txt`](Resources/SOURCES.txt)
에 있습니다. 같은 문서가 `MirrorQR.app/Contents/Resources/tools` 와 DMG 루트에 함께 들어가며,
앱의 **처음 설정 → 라이선스** 버튼으로 폴더를 열 수 있습니다.

## 라이선스

MirrorQR 자체 Swift 코드는 MIT 라이선스입니다 — [LICENSE](LICENSE).
번들 도구는 각자의 라이선스를 따릅니다(위 목록).

## 만든 사람

마이클정(Melach / 연화사진관)과 연화가 만들었습니다. 글로벌 오픈소스 공개를 위해 이름을
**MirrorQR** 로 정했습니다. 이슈와 풀 리퀘스트를 환영합니다.

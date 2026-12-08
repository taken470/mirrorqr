# 업데이트 피드 (`control.json`)

MirrorQR 은 앱 안에서 스스로 업데이트한다. 앱이 읽는 것은 저장소 루트의 `control.json`
한 파일이다.

> 버전별 변경 내역(업데이트 내역)은 이 문서가 아니라 [CHANGELOG.ko.md](../CHANGELOG.ko.md)(한국어) ·
> [CHANGELOG.md](../CHANGELOG.md)(English) 에 있다. 이 문서는 앱이 읽는 피드의 형식을 설명한다.

```
https://raw.githubusercontent.com/taken470/mirrorqr/main/control.json
https://raw.githubusercontent.com/taken470/droidqr/main/control.json   ← 예전 이름 (자동 전환)
```

저장소 이름이 `droidqr` → `mirrorqr` 로 바뀌었고, GitHub 이 옛 주소를 새 주소로 넘겨 준다.
예전 이름으로 만든 앱도 계속 업데이트를 받도록 앱은 두 주소를 차례로 시도한다
(`Sources/MirrorQRCore/UpdateFeed.swift` 의 `UpdateChannel`).

## 형식

```json
{
  "version": "1.2.8",
  "build": "12",
  "url": "https://github.com/taken470/mirrorqr/releases/download/v1.2.8/MirrorQR-v1.2.8.zip",
  "sha256": "…64자리 16진수…",
  "notes": "v1.2.8 — INJECT_EVENTS 차단 자동 안내 배너 · 앱 안 자주 묻는 질문(제조사별 설정·증상별 해결)\n· …",
  "release_url": "https://github.com/taken470/mirrorqr/releases/tag/v1.2.8"
}
```

| 칸 | 뜻 |
|---|---|
| `version` | 새 버전 번호 (`1.2.8`) — 지금 앱과 숫자로 견준다 |
| `build` | 빌드 번호 (`12`) — 번호가 같을 때만 견준다 |
| `url` | 내려받을 `.zip` 주소 (**https** 만 받는다) |
| `sha256` | 그 zip 의 sha256 — 다르면 설치하지 않는다 |
| `notes` | 업데이트 창에 보여 줄 소식 (8줄까지) |
| `release_url` | 릴리스 페이지 (없으면 그 버튼을 숨긴다) |

## 앱이 하는 일

1. 켜질 때 하루 한 번, 조용히 `control.json` 을 읽는다 — 실패·비공개·오프라인은 조용히 넘어간다
2. 새 버전이 있으면 「지금 업데이트 / 나중에」 창을 띄운다 (수동 확인은 메뉴·사이드바 버튼)
3. `.zip` 을 임시 폴더에 내려받아 **sha256 을 검증**하고, 다르면 멈춘다
4. 압축을 풀어 `MirrorQR.app` 을 확인하고, 도우미 스크립트가 실행 중인 앱이 끝나기를 기다렸다가
   번들을 바꾸고 새 버전을 연다 (실패하면 예전 번들을 되돌린다)

## 릴리스할 때

1. `Sources/MirrorQRCore/Version.swift` 의 `version`·`build` 를 올린다
2. `main` 에 밀어 CI(`build-macos.sh`)를 통과시킨다 — `dist/MirrorQR-v<버전>.zip` 과 `dist/sha256.txt` 가 나온다
3. 그 zip 을 `v<버전>` 태그의 릴리스 자산으로 올린다
4. **그 zip 의 sha256** 을 `control.json` 의 `sha256` 에 적고 `url`·`release_url`·`notes` 를 새 버전으로 고친다
5. `control.json` 을 `main` 에 올린다 — 다음 확인부터 새 버전을 권한다

zip 의 바이트는 빌드마다 달라지므로(압축 시각), sha256 은 **실제로 올린 자산**에서 다시 계산해 적는다:

```bash
shasum -a 256 MirrorQR-v1.2.8.zip
```

## 공개 상태

저장소는 **공개**(`taken470/mirrorqr`, MIT)이고 `control.json` 도 `main` 에 있다.
앱의 「업데이트 확인…」 은 이 피드를 읽어 새 버전이 있으면 바로 설치한다.

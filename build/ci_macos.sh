#!/bin/bash
# MirrorQR — macOS .app / .zip / .dmg 빌드·점검 (GitHub Actions macos-latest 용)
#   bash build/ci_macos.sh
#
# v1.1.0 부터 adb · scrcpy 를 앱 번들(Contents/Resources/tools)에 넣는다.
#   - scrcpy 공식 macOS 정적 빌드(+ 함께 들어 있는 adb)를 내려받아 사용한다.
#     → Homebrew·/opt/homebrew 의존성이 0. 깨끗한 맥에서도 .dmg 하나로 실행된다.
#   - arm64 · x86_64 두 벌을 받아 lipo 로 합치고, 실패하면 아키텍처별 파일로 둔다.
set -euo pipefail
cd "$(dirname "$0")/.."

APP_NAME="MirrorQR"
VERSION="$(sed -n 's/.*static let version = "\([^"]*\)".*/\1/p' Sources/MirrorQRCore/Version.swift | head -1)"
BUILD_NUMBER="$(sed -n 's/.*static let build = "\([^"]*\)".*/\1/p' Sources/MirrorQRCore/Version.swift | head -1)"
BUNDLE_ID="$(sed -n 's/.*static let bundleIdentifier = "\([^"]*\)".*/\1/p' Sources/MirrorQRCore/Version.swift | head -1)"
[ -n "$VERSION" ] || { echo "버전을 읽지 못했습니다 (Version.swift)"; exit 1; }

SCRCPY_VERSION="5.0.1"
SCRCPY_AARCH64_SHA="33611e51977a8289e2e124b220f727895181ef2eb9060e0987a4dc2db9cf0d6b"
SCRCPY_X86_64_SHA="31a5467a9e907f162b093267cbbab1276b15c6e709c2ea8159566a8d165beb50"
SCRCPY_BASE="https://github.com/Genymobile/scrcpy/releases/download/v${SCRCPY_VERSION}"

# 배포본에 함께 넣는 고지·소스 문서 (앱 번들 tools/ 와 DMG 루트에 같은 파일)
#   LICENSES.txt 가 나머지를 가리키므로 하나라도 빠지면 참조가 깨진다.
NOTICE_DOCS=(
  LICENSES.txt
  LICENSE-scrcpy.txt
  NOTICE-adb.txt
  LICENSE-LGPL-2.1.txt
  LICENSE-dav1d.txt
  LICENSE-SDL3.txt
  LICENSE-zlib.txt
  SOURCES.txt
)
# platform-tools 37.0.1 zip 안의 NOTICE.txt 원문 체크섬 (Resources/NOTICE-adb.txt 와 같아야 함)
ADB_NOTICE_SHA="356cc66516060e4da6bdc53e6f0bbb8e8101673f326b73c68d535eddd04dd7b1"

DIST="dist"
APP="$DIST/$APP_NAME.app"
TOOLS="$APP/Contents/Resources/tools"
CACHE="build/.tools-cache"
rm -rf "$DIST" build/AppIcon.iconset
mkdir -p "$DIST/shots" "$CACHE"

echo "::group::환경"
sw_vers || true
uname -m
swift --version
xcodebuild -version || true
echo "버전: $VERSION build $BUILD_NUMBER · 번들: $BUNDLE_ID"
echo "::endgroup::"

echo "::group::업데이트 피드 (control.json)"
python3 - "$VERSION" <<'PY'
import json, re, sys
version = sys.argv[1]
feed = json.load(open("control.json", encoding="utf-8"))
for key in ("version", "build", "url", "sha256", "notes", "release_url"):
    assert key in feed, f"control.json 에 {key} 가 없습니다"
assert re.fullmatch(r"\d+(\.\d+)*", str(feed["version"])), "version 형식이 아닙니다"
assert str(feed["url"]).startswith("https://"), "url 은 https 여야 합니다"
assert re.fullmatch(r"[0-9a-fA-F]{64}", str(feed["sha256"])), "sha256 은 64자리 16진수여야 합니다"
assert str(feed["version"]) == version, f"control.json({feed['version']}) 과 Version.swift({version}) 가 다릅니다"
print("control.json 확인 — version", feed["version"], "build", feed["build"], "·", len(str(feed["sha256"])), "자리 검증값")
PY
echo "::endgroup::"

echo "::group::아이콘"
if python3 -c "import PIL" >/dev/null 2>&1; then
  python3 build/make_icon.py
else
  echo "Pillow 없음 — 저장된 Resources/AppIcon.png 를 사용합니다."
fi
[ -f Resources/AppIcon.png ] || { echo "아이콘이 없습니다"; exit 1; }
# scrcpy 창 아이콘 · 연결 끊김 아이콘 (없으면 만들기만 하고, 있으면 저장된 것을 쓴다)
if [ ! -f Resources/scrcpy.png ] || [ ! -f Resources/disconnected.png ]; then
  python3 build/make_scrcpy_icons.py || { echo "scrcpy 아이콘을 만들지 못했습니다"; exit 1; }
fi
echo "::endgroup::"

echo "::group::단위 테스트 (swift test)"
if ! swift test 2>&1 | tee "$DIST/unit-tests.txt" | tail -40; then
  echo "--- 실패한 테스트"
  grep -E "error:|failed \(|XCTAssert" "$DIST/unit-tests.txt" | head -40 || true
  exit 1
fi
echo "::endgroup::"

echo "::group::릴리스 빌드"
if ! swift build -c release --arch arm64 --arch x86_64 2>&1 | tee "$DIST/build.txt"; then
  echo "유니버설 빌드 실패 → 이 러너의 기본 아키텍처로 다시 빌드합니다."
  swift build -c release 2>&1 | tee -a "$DIST/build.txt"
fi
tail -5 "$DIST/build.txt"

BIN=""
for candidate in \
  .build/apple/Products/Release/$APP_NAME \
  .build/release/$APP_NAME \
  .build/arm64-apple-macosx/release/$APP_NAME \
  .build/x86_64-apple-macosx/release/$APP_NAME; do
  if [ -x "$candidate" ]; then BIN="$candidate"; break; fi
done
if [ -z "$BIN" ]; then
  BIN="$(find .build -type f -name "$APP_NAME" -perm -111 | head -1)"
fi
[ -n "$BIN" ] && [ -x "$BIN" ] || { echo "빌드 산출물을 찾지 못했습니다"; exit 1; }
echo "바이너리: $BIN"
file "$BIN" | tee "$DIST/binary-arch.txt"
echo "::endgroup::"

echo "::group::.app 번들"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp -f "$BIN" "$APP/Contents/MacOS/$APP_NAME"
chmod +x "$APP/Contents/MacOS/$APP_NAME"

ICONSET="build/AppIcon.iconset"
mkdir -p "$ICONSET"
sips -z 16 16     Resources/AppIcon.png --out "$ICONSET/icon_16x16.png"      >/dev/null
sips -z 32 32     Resources/AppIcon.png --out "$ICONSET/icon_16x16@2x.png"   >/dev/null
sips -z 32 32     Resources/AppIcon.png --out "$ICONSET/icon_32x32.png"      >/dev/null
sips -z 64 64     Resources/AppIcon.png --out "$ICONSET/icon_32x32@2x.png"   >/dev/null
sips -z 128 128   Resources/AppIcon.png --out "$ICONSET/icon_128x128.png"    >/dev/null
sips -z 256 256   Resources/AppIcon.png --out "$ICONSET/icon_128x128@2x.png" >/dev/null
sips -z 256 256   Resources/AppIcon.png --out "$ICONSET/icon_256x256.png"    >/dev/null
sips -z 512 512   Resources/AppIcon.png --out "$ICONSET/icon_256x256@2x.png" >/dev/null
sips -z 512 512   Resources/AppIcon.png --out "$ICONSET/icon_512x512.png"    >/dev/null
cp -f Resources/AppIcon.png "$ICONSET/icon_512x512@2x.png"
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key><string>$APP_NAME</string>
  <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
  <key>CFBundleName</key><string>$APP_NAME</string>
  <key>CFBundleDisplayName</key><string>$APP_NAME</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$BUILD_NUMBER</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
  <key>LSUIElement</key><false/>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSHumanReadableCopyright</key><string>© 2026 MirrorQR Contributors</string>
  <key>CFBundleDevelopmentRegion</key><string>en</string>
  <key>CFBundleLocalizations</key>
  <array>
    <string>en</string>
    <string>ko</string>
  </array>
  <key>NSLocalNetworkUsageDescription</key><string>MirrorQR finds your Android phone on the same Wi-Fi to connect wirelessly.</string>
  <key>NSBonjourServices</key>
  <array>
    <string>_adb-tls-pairing._tcp</string>
    <string>_adb-tls-connect._tcp</string>
  </array>
</dict>
</plist>
PLIST

# 시스템 언어에 맞는 앱 이름·로컬 네트워크 안내 (한국어 macOS / 영어 macOS)
for lang in en ko; do
  mkdir -p "$APP/Contents/Resources/$lang.lproj"
done
cat > "$APP/Contents/Resources/en.lproj/InfoPlist.strings" <<'STRINGS'
"CFBundleDisplayName" = "MirrorQR";
"NSLocalNetworkUsageDescription" = "MirrorQR finds your Android phone on the same Wi-Fi to connect wirelessly.";
STRINGS
cat > "$APP/Contents/Resources/ko.lproj/InfoPlist.strings" <<'STRINGS'
"CFBundleDisplayName" = "MirrorQR";
"NSLocalNetworkUsageDescription" = "같은 와이파이에 있는 안드로이드 폰을 찾아 무선으로 연결하려면 로컬 네트워크 접근이 필요합니다.";
STRINGS
for lang in en ko; do plutil -lint "$APP/Contents/Resources/$lang.lproj/InfoPlist.strings" || true; done

plutil -lint "$APP/Contents/Info.plist"
echo "::endgroup::"

echo "::group::내장 도구 (adb · scrcpy $SCRCPY_VERSION)"
mkdir -p "$TOOLS"
A_TGZ="$CACHE/scrcpy-aarch64-v$SCRCPY_VERSION.tar.gz"
X_TGZ="$CACHE/scrcpy-x86_64-v$SCRCPY_VERSION.tar.gz"
fetch() {
  local url="$1" out="$2"
  if [ ! -s "$out" ]; then
    curl -fsSL --retry 3 --retry-delay 2 -o "$out" "$url"
  fi
}
fetch "$SCRCPY_BASE/scrcpy-macos-aarch64-v$SCRCPY_VERSION.tar.gz" "$A_TGZ"
fetch "$SCRCPY_BASE/scrcpy-macos-x86_64-v$SCRCPY_VERSION.tar.gz" "$X_TGZ"
echo "$SCRCPY_AARCH64_SHA  $A_TGZ" | shasum -a 256 -c -
echo "$SCRCPY_X86_64_SHA  $X_TGZ" | shasum -a 256 -c -

A_DIR="$CACHE/aarch64"
X_DIR="$CACHE/x86_64"
rm -rf "$A_DIR" "$X_DIR"
mkdir -p "$A_DIR" "$X_DIR"
tar xzf "$A_TGZ" -C "$A_DIR" --strip-components=1
tar xzf "$X_TGZ" -C "$X_DIR" --strip-components=1

# adb (인텔·애플 실리콘 겸용 fat) · scrcpy-server(공통) · 라이선스
cp -f "$A_DIR/adb" "$TOOLS/adb"
cp -f "$A_DIR/scrcpy-server" "$TOOLS/scrcpy-server"
cp -f "$A_DIR/LICENSE" "$TOOLS/LICENSE-scrcpy.txt"
cp -f Resources/LICENSES.txt "$TOOLS/LICENSES.txt"
chmod +x "$TOOLS/adb"
chmod 644 "$TOOLS/scrcpy-server" "$TOOLS/LICENSE-scrcpy.txt" "$TOOLS/LICENSES.txt"

# 고지·소스 문서 — LICENSES.txt · Apache 전문 · adb NOTICE · LGPL 전문 · BSD · zlib · SOURCES
#   저장소에 원문이 없으면 빌드를 멈춘다 (조용히 빠진 채 배포되지 않도록).
for doc in "${NOTICE_DOCS[@]}"; do
  src="Resources/$doc"
  if [ ! -f "$src" ]; then
    if [ -f "$TOOLS/$doc" ]; then continue; fi   # LICENSE-scrcpy.txt 처럼 위에서 복사한 문서
    echo "고지 문서가 없습니다: $src"; exit 1
  fi
  cp -f "$src" "$TOOLS/$doc"
done
for doc in "${NOTICE_DOCS[@]}"; do chmod 644 "$TOOLS/$doc"; done

echo "$ADB_NOTICE_SHA  $TOOLS/NOTICE-adb.txt" | shasum -a 256 -c -

# scrcpy 창 아이콘 · 연결 끊김 아이콘 (tools/icons)
#   없으면 scrcpy 가 `ERROR: Could not load disconnected icon` 같은 줄을 남겨
#   사용자가 앱 고장으로 오해한다. AppModel 이 SCRCPY_ICON_DIR 로 이 폴더를 넘긴다.
ICONS="$TOOLS/icons"
mkdir -p "$ICONS"
for icon in scrcpy.png disconnected.png; do
  [ -f "Resources/$icon" ] || { echo "아이콘이 없습니다: Resources/$icon"; exit 1; }
  cp -f "Resources/$icon" "$ICONS/$icon"
  chmod 644 "$ICONS/$icon"
done
ls -la "$ICONS"

# scrcpy — 두 아키텍처를 하나로 합쳐 본다. 안 되면 아키텍처별 파일로 둔다.
if lipo -create "$A_DIR/scrcpy" "$X_DIR/scrcpy" -output "$TOOLS/scrcpy" 2>"$DIST/lipo.txt" \
   && lipo -archs "$TOOLS/scrcpy" | grep -q arm64 \
   && lipo -archs "$TOOLS/scrcpy" | grep -q x86_64; then
  echo "scrcpy: 유니버설 ($(lipo -archs "$TOOLS/scrcpy"))"
else
  echo "lipo 합치기 실패 — 아키텍처별 파일로 넣습니다."
  cat "$DIST/lipo.txt" || true
  cp -f "$A_DIR/scrcpy" "$TOOLS/scrcpy-arm64"
  cp -f "$X_DIR/scrcpy" "$TOOLS/scrcpy-x86_64"
  cp -f "$A_DIR/scrcpy" "$TOOLS/scrcpy"
fi
chmod +x "$TOOLS/scrcpy" "$TOOLS"/scrcpy-* 2>/dev/null || true

ARCH_FILES=("$TOOLS/adb" "$TOOLS/scrcpy" "$TOOLS/scrcpy-arm64" "$TOOLS/scrcpy-x86_64")

echo "--- 아키텍처"
for f in "${ARCH_FILES[@]}"; do
  if [ -f "$f" ]; then printf '%s: ' "$(basename "$f")"; lipo -archs "$f"; fi
done
echo "--- 크기"
du -sh "$TOOLS"
ls -la "$TOOLS"
echo "::endgroup::"

echo "::group::의존성 검증 (외부 경로 0건)"
{
  for f in "${ARCH_FILES[@]}"; do
    [ -f "$f" ] || continue
    echo "## $(basename "$f")"
    otool -L "$f"
  done
} > "$DIST/tools-otool.txt" 2>&1
cat "$DIST/tools-otool.txt"

# otool -L 의 각 의존성(탭으로 시작하는 줄)이 시스템 경로인지 확인한다.
BAD=$(awk '/^\t/{print $1}' "$DIST/tools-otool.txt" | grep -vE '^(/usr/lib/|/System/|@)' | sort -u || true)
if [ -n "$BAD" ]; then
  echo "번들 밖 경로를 참조합니다:"
  echo "$BAD"
  exit 1
fi
echo "외부(Homebrew·사용자 폴더) 의존성: 0건"
grep -c '/opt/homebrew\|/usr/local\|/Users/' "$DIST/tools-otool.txt" | sed 's/^/Homebrew·사용자 경로 언급: /' || true
if grep -E '^\t.*(/opt/homebrew|/usr/local|/Users/)' "$DIST/tools-otool.txt"; then
  echo "Homebrew·사용자 경로 의존성이 남아 있습니다"
  exit 1
fi
echo "::endgroup::"

echo "::group::서명 (ad-hoc) · 구조 점검"
for f in "${ARCH_FILES[@]}"; do
  if [ -f "$f" ]; then codesign --force --sign - --timestamp=none "$f"; fi
done
codesign --force --deep --sign - --timestamp=none "$APP"
codesign --verify --strict --verbose=2 "$APP"
codesign -dv --verbose=4 "$APP" 2>&1 | sed -n '1,10p'
for f in "$TOOLS/adb" "$TOOLS/scrcpy"; do
  codesign --verify --strict --verbose=2 "$f" 2>&1 | tail -1
done
plutil -p "$APP/Contents/Info.plist" > "$DIST/info-plist.txt"
cat "$DIST/info-plist.txt"
echo "::endgroup::"

echo "::group::자체 점검 (실행 · 내장 도구 포함)"
"$APP/Contents/MacOS/$APP_NAME" --version | tee "$DIST/version.txt"
"$APP/Contents/MacOS/$APP_NAME" --selftest | tee "$DIST/selftest.txt"
grep -q "SELFTEST OK" "$DIST/selftest.txt" || { echo "자체 점검 실패"; exit 1; }
grep -q "번들 adb 실행" "$DIST/selftest.txt" || { echo "번들 adb 실행 점검 누락"; exit 1; }
grep -q "번들 scrcpy 실행" "$DIST/selftest.txt" || { echo "번들 scrcpy 실행 점검 누락"; exit 1; }
# scrcpy 가 경고 없이 창을 열려면 아이콘 두 개가 앱 번들에 있어야 한다
for icon in "$TOOLS/icons/scrcpy.png" "$TOOLS/icons/disconnected.png"; do
  [ -f "$icon" ] || { echo "번들 아이콘이 없습니다: $icon"; exit 1; }
done
grep -q "번들 scrcpy 아이콘 — " "$DIST/selftest.txt" || { echo "번들 scrcpy 아이콘 점검 누락"; exit 1; }

"$APP/Contents/MacOS/$APP_NAME" --render-shots "$DIST/shots" | tee "$DIST/shots.txt"
grep -q "SHOTS OK" "$DIST/shots.txt" || { echo "화면 캡처 실패"; exit 1; }
# 영어·한국어 화면이 모두 그려졌는지 (시스템 언어 자동 전환 확인)
for shot in en/01-connect en/02-pairing en/03-guide en/03b-guide-full-samsung en/03c-guide-full-xiaomi \
            ko/01-connect ko/02-pairing ko/03-guide ko/03b-guide-full-samsung ko/03c-guide-full-xiaomi \
            en/05-input-warning ko/05-input-warning en/06-scrcpy-warnings ko/06-scrcpy-warnings \
            en/07-adb-conflict ko/07-adb-conflict en/08-transfer ko/08-transfer \
            en/09-inject-events ko/09-inject-events en/10-guide-faq ko/10-guide-faq; do
  [ -f "$DIST/shots/$shot.png" ] || { echo "샷이 없습니다: $shot.png"; exit 1; }
  sips -g pixelWidth -g pixelHeight "$DIST/shots/$shot.png" | tail -2
done

# 워크플로의 산출물 경로(dist/shots/*.png)에 들어가도록 대표 샷을 위로 복사한다.
for lang in en ko; do
  for shot in 01-connect 02-pairing 03-guide 05-input-warning 06-scrcpy-warnings 07-adb-conflict 08-transfer 09-inject-events 10-guide-faq; do
    src="$DIST/shots/$lang/$shot.png"
    [ -f "$src" ] && cp -f "$src" "$DIST/shots/$shot-$lang.png"
  done
done
# README 가 가리키는 대표 스크린샷
cp -f "$DIST/shots/en/01-connect.png" "$DIST/screenshot-en.png"
cp -f "$DIST/shots/ko/01-connect.png" "$DIST/screenshot-ko.png"
echo "::endgroup::"

echo "::group::다른 위치·공백/한글 경로에서 실행"
MOVE_DIR="$(mktemp -d)"
mkdir -p "$MOVE_DIR/테스트 폴더"
cp -R "$APP" "$MOVE_DIR/테스트 폴더/"
MOVED="$MOVE_DIR/테스트 폴더/$APP_NAME.app"
"$MOVED/Contents/MacOS/$APP_NAME" --version
"$MOVED/Contents/MacOS/$APP_NAME" --selftest > "$DIST/selftest-moved.txt" 2>&1 || {
  tail -30 "$DIST/selftest-moved.txt"; echo "다른 위치 실행 점검 실패"; exit 1;
}
grep -q "SELFTEST OK" "$DIST/selftest-moved.txt" || { echo "다른 위치 자체 점검 실패"; exit 1; }
grep -E "번들 adb —|번들 scrcpy —|번들 scrcpy-server —" "$DIST/selftest-moved.txt" | tee -a "$DIST/tools.txt" || true
echo "다른 위치에서도 내장 도구를 찾았습니다"

# Homebrew 가 없는 깨끗한 맥을 흉내 낸다 (PATH 최소화 + 환경 비우기).
env -i HOME="$HOME" TMPDIR="${TMPDIR:-/tmp}" PATH="/usr/bin:/bin" "$MOVED/Contents/MacOS/$APP_NAME" --selftest > "$DIST/selftest-clean.txt" 2>&1 || {
  tail -30 "$DIST/selftest-clean.txt"; echo "깨끗한 PATH 실행 점검 실패"; exit 1;
}
grep -q "SELFTEST OK" "$DIST/selftest-clean.txt" || { echo "깨끗한 PATH 자체 점검 실패"; exit 1; }
if grep -E "INFO (adb|scrcpy) — " "$DIST/selftest-clean.txt" | grep -v "Contents/Resources/tools" ; then
  echo "깨끗한 PATH 에서 시스템 도구로 새어 나갔습니다"; exit 1
fi
grep -E "INFO (adb|scrcpy) — " "$DIST/selftest-clean.txt" | tee -a "$DIST/tools.txt"
echo "깨끗한 PATH 에서도 내장 도구만 사용했습니다"
rm -rf "$MOVE_DIR"
echo "::endgroup::"

echo "::group::앱 실행 점검 (--smoke)"
set +e
perl -e 'alarm 60; exec @ARGV' "$APP/Contents/MacOS/$APP_NAME" --smoke > "$DIST/smoke.txt" 2>&1
SMOKE_EXIT=$?
set -e
cat "$DIST/smoke.txt"
if [ "$SMOKE_EXIT" = "0" ] && grep -q "SMOKE OK" "$DIST/smoke.txt"; then
  echo "앱 실행 점검: 통과" | tee -a "$DIST/tools.txt"
else
  echo "앱 실행 점검: 실패 (exit $SMOKE_EXIT) — 창을 열 수 없는 러너일 수 있어 빌드는 계속합니다."
fi
echo "::endgroup::"

echo "::group::zip / dmg"
ZIP="$DIST/$APP_NAME-v$VERSION.zip"
ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIP"

STAGE="$(mktemp -d)"
cp -R "$APP" "$STAGE/"
for doc in "${NOTICE_DOCS[@]}"; do
  [ -f "$TOOLS/$doc" ] || { echo "앱 번들에 고지 문서가 없습니다: $doc"; exit 1; }
  cp -f "$TOOLS/$doc" "$STAGE/$doc"
done
ln -s /Applications "$STAGE/Applications"
DMG="$DIST/$APP_NAME-v$VERSION.dmg"
hdiutil create -volname "$APP_NAME $VERSION" -srcfolder "$STAGE" -ov -format UDZO "$DMG" >/dev/null
hdiutil verify "$DMG" | tail -2

echo "::group::배포본 고지 문서 포함 확인 (앱 번들 · DMG 스테이지)"
{
  echo "문서 | 앱 번들 tools/ | DMG 루트 | SHA256(앱 번들)"
  echo "---|---|---|---"
  for doc in "${NOTICE_DOCS[@]}"; do
    in_bundle="없음"; in_dmg="없음"
    if [ -f "$TOOLS/$doc" ]; then in_bundle="있음"; fi
    if [ -f "$STAGE/$doc" ]; then in_dmg="있음"; fi
    echo "$doc | $in_bundle | $in_dmg | $(shasum -a 256 "$TOOLS/$doc" | cut -d' ' -f1)"
  done
} | tee "$DIST/licenses-check.txt"
for doc in "${NOTICE_DOCS[@]}"; do
  [ -f "$TOOLS/$doc" ] || { echo "고지 문서 누락(앱 번들): $doc"; exit 1; }
  [ -f "$STAGE/$doc" ] || { echo "고지 문서 누락(DMG): $doc"; exit 1; }
  grep -qx "$doc | 있음 | 있음 | .*" "$DIST/licenses-check.txt" \
    || { echo "고지 문서 확인 실패: $doc"; cat "$DIST/licenses-check.txt"; exit 1; }
done
echo "고지 문서 ${#NOTICE_DOCS[@]}종을 앱 번들 tools/ 와 DMG 루트에 모두 넣었습니다"
echo "::endgroup::"

# 실제 DMG 를 붙여 루트에 고지 문서가 보이는지 확인한다 (사용자가 고지문을 찾는 자리).
MOUNT_POINT="$(mktemp -d)"
if hdiutil attach "$DMG" -readonly -nobrowse -noautoopen -mountpoint "$MOUNT_POINT" > "$DIST/dmg-attach.txt" 2>&1; then
  echo "--- DMG 루트"
  ls -la "$MOUNT_POINT" | tee -a "$DIST/dmg-attach.txt"
  for doc in "${NOTICE_DOCS[@]}"; do
    if [ ! -f "$MOUNT_POINT/$doc" ]; then
      echo "DMG 루트에 고지 문서가 없습니다: $doc"
      hdiutil detach "$MOUNT_POINT" -force >/dev/null 2>&1 || true
      exit 1
    fi
  done
  echo "DMG 루트에서 고지 문서 ${#NOTICE_DOCS[@]}종 확인"
  hdiutil detach "$MOUNT_POINT" -force > "$DIST/dmg-detach.txt" 2>&1 || true
else
  echo "DMG 를 바로 붙이지 못했습니다 — 스테이지 검증 결과로 갈음합니다 (dist/dmg-attach.txt 참고)"
fi
rmdir "$MOUNT_POINT" 2>/dev/null || true
rm -rf "$STAGE"

( cd "$DIST" && shasum -a 256 "$(basename "$ZIP")" "$(basename "$DMG")" | tee sha256.txt )
ls -la "$ZIP" "$DMG"
echo "::endgroup::"

{
  echo "### MirrorQR v$VERSION — macOS 빌드 결과"
  echo '```'
  tail -6 "$DIST/selftest.txt"
  echo '---'
  cat "$DIST/shots.txt"
  echo '```'
  cat "$DIST/sha256.txt"
} >> "${GITHUB_STEP_SUMMARY:-/dev/null}"

echo "완료: $DMG, $ZIP"

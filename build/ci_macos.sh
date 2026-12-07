#!/bin/bash
# DroidQR — macOS .app / .zip / .dmg 빌드·점검 (GitHub Actions macos-latest 용)
#   bash build/ci_macos.sh
set -euo pipefail
cd "$(dirname "$0")/.."

APP_NAME="DroidQR"
VERSION="$(sed -n 's/.*static let version = "\([^"]*\)".*/\1/p' Sources/DroidQRCore/Version.swift | head -1)"
BUILD_NUMBER="$(sed -n 's/.*static let build = "\([^"]*\)".*/\1/p' Sources/DroidQRCore/Version.swift | head -1)"
BUNDLE_ID="$(sed -n 's/.*static let bundleIdentifier = "\([^"]*\)".*/\1/p' Sources/DroidQRCore/Version.swift | head -1)"
[ -n "$VERSION" ] || { echo "버전을 읽지 못했습니다 (Version.swift)"; exit 1; }

DIST="dist"
APP="$DIST/$APP_NAME.app"
rm -rf "$DIST" build/AppIcon.iconset
mkdir -p "$DIST/shots"

echo "::group::환경"
sw_vers || true
swift --version
xcodebuild -version || true
echo "버전: $VERSION build $BUILD_NUMBER · 번들: $BUNDLE_ID"
echo "::endgroup::"

echo "::group::아이콘"
if python3 -c "import PIL" >/dev/null 2>&1; then
  python3 build/make_icon.py
else
  echo "Pillow 없음 — 저장된 Resources/AppIcon.png 를 사용합니다."
fi
[ -f Resources/AppIcon.png ] || { echo "아이콘이 없습니다"; exit 1; }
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
  <key>NSHumanReadableCopyright</key><string>연화사진관 · DroidQR</string>
  <key>NSLocalNetworkUsageDescription</key><string>같은 와이파이에 있는 안드로이드 폰을 찾아 무선으로 연결하려면 로컬 네트워크 접근이 필요합니다.</string>
  <key>NSBonjourServices</key>
  <array>
    <string>_adb-tls-pairing._tcp</string>
    <string>_adb-tls-connect._tcp</string>
  </array>
</dict>
</plist>
PLIST

plutil -lint "$APP/Contents/Info.plist"
echo "::endgroup::"

echo "::group::서명 (ad-hoc) · 구조 점검"
codesign --force --deep --sign - --timestamp=none "$APP"
codesign --verify --strict --verbose=2 "$APP"
codesign -dv --verbose=4 "$APP" 2>&1 | sed -n '1,10p'
plutil -p "$APP/Contents/Info.plist" > "$DIST/info-plist.txt"
cat "$DIST/info-plist.txt"
echo "::endgroup::"

echo "::group::자체 점검 (실행)"
"$APP/Contents/MacOS/$APP_NAME" --version | tee "$DIST/version.txt"
"$APP/Contents/MacOS/$APP_NAME" --selftest | tee "$DIST/selftest.txt"
grep -q "SELFTEST OK" "$DIST/selftest.txt" || { echo "자체 점검 실패"; exit 1; }

"$APP/Contents/MacOS/$APP_NAME" --render-shots "$DIST/shots" | tee "$DIST/shots.txt"
grep -q "SHOTS OK" "$DIST/shots.txt" || { echo "화면 캡처 실패"; exit 1; }
for shot in 01-connect 02-pairing 03-guide 03b-guide-full; do
  [ -f "$DIST/shots/$shot.png" ] || { echo "샷이 없습니다: $shot.png"; exit 1; }
  sips -g pixelWidth -g pixelHeight "$DIST/shots/$shot.png" | tail -2
done
echo "::endgroup::"

echo "::group::앱 실행 점검 (--smoke)"
set +e
perl -e 'alarm 60; exec @ARGV' "$APP/Contents/MacOS/$APP_NAME" --smoke > "$DIST/smoke.txt" 2>&1
SMOKE_EXIT=$?
set -e
cat "$DIST/smoke.txt"
if [ "$SMOKE_EXIT" = "0" ] && grep -q "SMOKE OK" "$DIST/smoke.txt"; then
  echo "앱 실행 점검: 통과"
else
  echo "앱 실행 점검: 실패 (exit $SMOKE_EXIT) — 창을 열 수 없는 러너일 수 있어 빌드는 계속합니다."
fi
echo "::endgroup::"

echo "::group::zip / dmg"
ZIP="$DIST/$APP_NAME-v$VERSION.zip"
ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIP"

STAGE="$(mktemp -d)"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
DMG="$DIST/$APP_NAME-v$VERSION.dmg"
hdiutil create -volname "$APP_NAME $VERSION" -srcfolder "$STAGE" -ov -format UDZO "$DMG" >/dev/null
hdiutil verify "$DMG" | tail -2
rm -rf "$STAGE"

( cd "$DIST" && shasum -a 256 "$(basename "$ZIP")" "$(basename "$DMG")" | tee sha256.txt )
ls -la "$ZIP" "$DMG"
echo "::endgroup::"

{
  echo "### DroidQR v$VERSION — macOS 빌드 결과"
  echo '```'
  tail -6 "$DIST/selftest.txt"
  echo '---'
  cat "$DIST/shots.txt"
  echo '```'
  cat "$DIST/sha256.txt"
} >> "${GITHUB_STEP_SUMMARY:-/dev/null}"

echo "완료: $DMG, $ZIP"

#!/bin/bash
# 编译 HiddenReader（隐阅）并打包成 dist/隐阅.app
set -euo pipefail

cd "$(dirname "$0")/.."
ROOT="$(pwd)"
BUILD="$ROOT/build"
DIST="$ROOT/dist"
APP="$DIST/隐阅.app"
APPNAME="HiddenReader"

echo "==> [1/4] 编译 ${APPNAME}（release, arm64）..."
mkdir -p "$BUILD"
swiftc -swift-version 5 -O -module-name HiddenReader \
    -target arm64-apple-macos13.0 \
    Sources/Core/*.swift Sources/App/*.swift \
    -framework AppKit -framework Carbon \
    -o "$BUILD/$APPNAME"

echo "==> [2/4] 生成应用图标..."
if [ ! -f "$BUILD/icon_1024.png" ]; then
    swiftc -swift-version 5 scripts/make_icon.swift -o "$BUILD/make_icon" -framework AppKit
    "$BUILD/make_icon" "$BUILD/icon_1024.png"
fi

ICONSET="$BUILD/AppIcon.iconset"
rm -rf "$ICONSET"
mkdir -p "$ICONSET"
for spec in "16 16x16" "32 16x16@2x" "32 32x32" "64 32x32@2x" \
            "128 128x128" "256 128x128@2x" "256 256x256" "512 256x256@2x" \
            "512 512x512" "1024 512x512@2x"; do
    size="${spec%% *}"
    name="${spec#* }"
    sips -z "$size" "$size" "$BUILD/icon_1024.png" --out "$ICONSET/icon_$name.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$BUILD/AppIcon.icns"

echo "==> [3/4] 组装 .app..."
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BUILD/$APPNAME" "$APP/Contents/MacOS/$APPNAME"
cp "$ROOT/Resources/sample-book.txt" "$APP/Contents/Resources/sample-book.txt"
cp "$BUILD/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDevelopmentRegion</key>
	<string>zh_CN</string>
	<key>CFBundleDisplayName</key>
	<string>隐阅</string>
	<key>CFBundleExecutable</key>
	<string>HiddenReader</string>
	<key>CFBundleIconFile</key>
	<string>AppIcon</string>
	<key>CFBundleIdentifier</key>
	<string>com.moyu.hiddenreader</string>
	<key>CFBundleInfoDictionaryVersion</key>
	<string>6.0</string>
	<key>CFBundleName</key>
	<string>隐阅</string>
	<key>CFBundlePackageType</key>
	<string>APPL</string>
	<key>CFBundleShortVersionString</key>
	<string>1.0.0</string>
	<key>CFBundleVersion</key>
	<string>1</string>
	<key>LSMinimumSystemVersion</key>
	<string>13.0</string>
	<key>LSUIElement</key>
	<true/>
	<key>NSHighResolutionCapable</key>
	<true/>
	<key>NSPrincipalClass</key>
	<string>NSApplication</string>
	<key>NSHumanReadableCopyright</key>
	<string>隐阅 HiddenReader — 本地 TXT 摸鱼阅读器</string>
</dict>
</plist>
PLIST

printf 'APPL????' > "$APP/Contents/PkgInfo"
plutil -lint "$APP/Contents/Info.plist" >/dev/null

echo "==> [4/4] ad-hoc 签名..."
xattr -cr "$APP" 2>/dev/null || true
codesign --force --sign - "$APP" 2>&1 | tail -1
codesign --verify --deep --strict "$APP"
echo "✔ 已生成: $APP"
du -sh "$APP"

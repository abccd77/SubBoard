#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
BUILD_DIR="$ROOT_DIR/build"
APP_BUNDLE="$BUILD_DIR/SubBoard.app"
APPEX_BUNDLE="$APP_BUNDLE/Contents/PlugIns/SubBoardWidgetExtension.appex"
INSTALL_DIR="/Applications"
if [ ! -w "$INSTALL_DIR" ]; then
  INSTALL_DIR="$HOME/Applications"
fi
INSTALLED_APP="$INSTALL_DIR/SubBoard.app"

if ! command -v swiftc >/dev/null 2>&1; then
  echo "❌ 未检测到 swiftc。请先安装 macOS Command Line Tools: xcode-select --install"
  exit 1
fi

SDK="$(xcrun --show-sdk-path)"
ARCH="$(uname -m)"
TARGET="${ARCH}-apple-macos14.0"

shopt -s nullglob
SHARED_SOURCES=("$ROOT_DIR"/Shared/*.swift)
APP_SOURCES=("$ROOT_DIR"/App/*.swift)
WIDGET_SOURCES=("$ROOT_DIR"/WidgetExtension/*.swift)
shopt -u nullglob

if [ ${#SHARED_SOURCES[@]} -eq 0 ] || [ ${#APP_SOURCES[@]} -eq 0 ] || [ ${#WIDGET_SOURCES[@]} -eq 0 ]; then
  echo "❌ 缺少 Swift 源文件，请确认 Shared/、App/、WidgetExtension/ 目录完整。"
  exit 1
fi

echo "==> 清理旧构建..."
rm -rf "$BUILD_DIR"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"
mkdir -p "$APPEX_BUNDLE/Contents/MacOS" "$APPEX_BUNDLE/Contents/Resources"

echo "==> 1/4 编译宿主 App (SubBoard) [${TARGET}]..."
swiftc \
  -parse-as-library \
  -O \
  -sdk "$SDK" \
  -target "$TARGET" \
  -framework SwiftUI \
  -framework WidgetKit \
  -framework AppKit \
  -framework Foundation \
  "${SHARED_SOURCES[@]}" \
  "${APP_SOURCES[@]}" \
  -o "$APP_BUNDLE/Contents/MacOS/SubBoard"

cp "$ROOT_DIR/App/Info.plist" "$APP_BUNDLE/Contents/Info.plist"
if [ -f "$ROOT_DIR/Resources/AppIcon.icns" ]; then
  cp "$ROOT_DIR/Resources/AppIcon.icns" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
fi
if [ -d "$ROOT_DIR/Resources/BrandIcons" ]; then
  rm -rf "$APP_BUNDLE/Contents/Resources/BrandIcons"
  cp -R "$ROOT_DIR/Resources/BrandIcons" "$APP_BUNDLE/Contents/Resources/BrandIcons"
fi

echo "==> 2/4 编译原生 WidgetKit 扩展 (SubBoardWidgetExtension) [${TARGET}]..."
swiftc \
  -parse-as-library \
  -O \
  -sdk "$SDK" \
  -target "$TARGET" \
  -application-extension \
  -Xlinker -e -Xlinker _NSExtensionMain \
  -framework SwiftUI \
  -framework WidgetKit \
  -framework AppIntents \
  -framework Foundation \
  "${SHARED_SOURCES[@]}" \
  "${WIDGET_SOURCES[@]}" \
  -o "$APPEX_BUNDLE/Contents/MacOS/SubBoardWidgetExtension"

cp "$ROOT_DIR/WidgetExtension/Info.plist" "$APPEX_BUNDLE/Contents/Info.plist"
if [ -d "$ROOT_DIR/Resources/BrandIcons" ]; then
  rm -rf "$APPEX_BUNDLE/Contents/Resources/BrandIcons"
  cp -R "$ROOT_DIR/Resources/BrandIcons" "$APPEX_BUNDLE/Contents/Resources/BrandIcons"
fi

echo "==> 2.5/4 生成 AppIntents 元数据 (Metadata.appintents)..."
python3 "$ROOT_DIR/scripts/gen_appintents_metadata.py" \
  "$APPEX_BUNDLE/Contents/MacOS/SubBoardWidgetExtension" \
  "$APPEX_BUNDLE/Contents/Resources/Metadata.appintents"

echo "==> 3/4 签名 .appex 与 .app..."
SIGN_IDENTITY="${CODESIGN_IDENTITY:-}"
if [ -z "$SIGN_IDENTITY" ]; then
  SIGN_IDENTITY="$(security find-identity -v -p codesigning 2>/dev/null | awk -F'"' '/Apple Development/ {print $2; exit}')"
fi
if [ -n "$SIGN_IDENTITY" ]; then
  echo "    使用开发证书签名: $SIGN_IDENTITY"
  codesign --force --sign "$SIGN_IDENTITY" \
    --entitlements "$ROOT_DIR/WidgetExtension/Widget.entitlements" \
    --options runtime \
    "$APPEX_BUNDLE"
  codesign --force --sign "$SIGN_IDENTITY" \
    --options runtime \
    "$APP_BUNDLE"
else
  echo "    未找到 Apple Development 证书，回退为 Ad-hoc 签名"
  codesign --force --sign - \
    --entitlements "$ROOT_DIR/WidgetExtension/Widget.entitlements" \
    --timestamp=none \
    "$APPEX_BUNDLE"
  codesign --force --sign - \
    --timestamp=none \
    "$APP_BUNDLE"
fi

echo "==> 4/4 安装到 $INSTALLED_APP 并注册到 macOS 小组件系统..."
mkdir -p "$INSTALL_DIR"
rm -rf "$INSTALLED_APP"
cp -R "$APP_BUNDLE" "$INSTALLED_APP"

# 向 LaunchServices 与 PlugInKit 注册 App 和 Widget 扩展
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$INSTALLED_APP" || true
pluginkit -a "$INSTALLED_APP/Contents/PlugIns/SubBoardWidgetExtension.appex" || true
pluginkit -e use -i com.subboard.app.widget || true

# 刷新系统小组件守护进程与编辑面板缓存，确保无需重启即可在「编辑小组件」中搜到
killall chronod 2>/dev/null || true
killall NotificationCenter 2>/dev/null || true

# 同步最新数据到 Widget 沙盒并触发一次刷新
SUB_CLI=""
if [ -f "$HOME/.agents/skills/subscription-manager/scripts/sub_cli.py" ]; then
  SUB_CLI="$HOME/.agents/skills/subscription-manager/scripts/sub_cli.py"
elif [ -f "$ROOT_DIR/skills/subscription-manager/scripts/sub_cli.py" ]; then
  SUB_CLI="$ROOT_DIR/skills/subscription-manager/scripts/sub_cli.py"
fi

if [ -n "$SUB_CLI" ] && command -v python3 >/dev/null 2>&1; then
  python3 "$SUB_CLI" sync || true
fi

echo ""
echo "✅ 构建与安装完成: $INSTALLED_APP"
echo "👉 验证插件注册状态:"
pluginkit -m -v -i com.subboard.app.widget || true

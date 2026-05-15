#!/bin/bash
# AutoClicker.app をビルドするスクリプト
#
# 使い方:
#   cd このフォルダ
#   chmod +x build.sh
#   ./build.sh
#
# 必要なもの: Xcode Command Line Tools (swiftc, codesign)
#   入っていなければ: xcode-select --install
#
# オプション:
#   UNIVERSAL=1 ./build.sh   # arm64 + x86_64 のユニバーサルバイナリを作成

set -e

APP_NAME="AutoClicker"
SRC="AutoClicker.swift"
PLIST="Info.plist"
BUILD_DIR="build"
APP_BUNDLE="${BUILD_DIR}/${APP_NAME}.app"
MACOS_DIR="${APP_BUNDLE}/Contents/MacOS"
RES_DIR="${APP_BUNDLE}/Contents/Resources"

# クリーンアップ & ディレクトリ作成
rm -rf "${APP_BUNDLE}"
mkdir -p "${MACOS_DIR}" "${RES_DIR}"

echo "==> Swift をコンパイル中..."

if [ "${UNIVERSAL}" = "1" ]; then
    # arm64 と x86_64 を別々にビルドして lipo で結合
    swiftc -O -parse-as-library -target arm64-apple-macos13.0  -o "${BUILD_DIR}/${APP_NAME}.arm64"  "${SRC}"
    swiftc -O -parse-as-library -target x86_64-apple-macos13.0 -o "${BUILD_DIR}/${APP_NAME}.x86_64" "${SRC}"
    lipo -create -output "${MACOS_DIR}/${APP_NAME}" \
        "${BUILD_DIR}/${APP_NAME}.arm64" \
        "${BUILD_DIR}/${APP_NAME}.x86_64"
    rm -f "${BUILD_DIR}/${APP_NAME}.arm64" "${BUILD_DIR}/${APP_NAME}.x86_64"
else
    # 現在のアーキでビルド
    swiftc -O -parse-as-library -o "${MACOS_DIR}/${APP_NAME}" "${SRC}"
fi

echo "==> Info.plist をコピー..."
cp "${PLIST}" "${APP_BUNDLE}/Contents/Info.plist"

echo "==> アドホック署名 (Gatekeeper 用)..."
codesign --force --deep --sign - "${APP_BUNDLE}" || true

echo ""
echo "✅ ビルド完了: ${APP_BUNDLE}"
echo ""
echo "起動方法:"
echo "  open '${APP_BUNDLE}'"
echo ""
echo "または ${APP_BUNDLE} をダブルクリックしてください。"
echo "初回起動時に「アクセシビリティ」「入力監視」の許可ダイアログが出るので許可してください。"

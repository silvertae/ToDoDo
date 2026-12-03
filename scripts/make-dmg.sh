#!/bin/bash
# ToDoDo를 Release로 archive해서 배포용 .dmg(dist/ToDoDo-<버전>.dmg)를 만든다.
# Developer ID 서명/공증이 없는 로컬 서명(-) 빌드라서,
# 새 Mac에서 처음 열 때는: 시스템 설정 → 개인정보 보호 및 보안 → "그래도 열기"
set -euo pipefail

# 저장소 루트로 이동 (스크립트 위치 기준)
cd "$(dirname "$0")/.."

# 1. 버전 읽기 (MARKETING_VERSION)
VERSION=$(xcodebuild -scheme ToDoDo -configuration Release -showBuildSettings 2>/dev/null \
  | awk -F' = ' '/^ *MARKETING_VERSION = /{ if (v=="") v=$2 } END { print v }')
if [ -z "$VERSION" ]; then
  echo "MARKETING_VERSION을 읽지 못했습니다." >&2
  exit 1
fi
echo "버전: $VERSION"

# 2. archive (Developer Program 미가입이라 로컬 서명 '-'로 고정)
rm -rf build/Release/ToDoDo.xcarchive
xcodebuild archive \
  -scheme ToDoDo \
  -configuration Release \
  -destination 'generic/platform=macOS' \
  -archivePath build/Release/ToDoDo.xcarchive \
  CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM=

# 3. Xcode의 "Copy App"과 같은 일: .app을 staging 폴더에 복사하고 /Applications 바로가기 추가
APP="build/Release/ToDoDo.xcarchive/Products/Applications/ToDoDo.app"
STAGING="build/dmg-staging"
rm -rf "$STAGING"
mkdir -p "$STAGING"
cp -R "$APP" "$STAGING/"
ln -s /Applications "$STAGING/Applications"

# 4. .dmg 만들기
DMG="dist/ToDoDo-$VERSION.dmg"
mkdir -p dist
hdiutil create -volname ToDoDo -srcfolder "$STAGING" -ov -format UDZO "$DMG"

# 5. 안내
echo ""
echo "만든 파일: $(pwd)/$DMG"
echo "처음 열 때 앱이 막히면: 시스템 설정 → 개인정보 보호 및 보안 → \"그래도 열기\""

#!/bin/zsh
set -euo pipefail

ROOT=${0:A:h:h}
APP=${1:-/Applications/MySTT Dev.app}

(cd $ROOT/core && cargo build --release --config "build.rustflags=['--remap-path-prefix=$HOME=~']")
swift build -c release --package-path $ROOT -Xlinker -S

rm -rf $APP
mkdir -p $APP/Contents/MacOS $APP/Contents/Resources
cp $ROOT/.build/release/MySTT $APP/Contents/MacOS/MySTT
cp $ROOT/Resources/sounds/*.wav $ROOT/Resources/AppIcon.icns $ROOT/Resources/config.json $APP/Contents/Resources/
cp $ROOT/LICENSE $ROOT/THIRD_PARTY_NOTICES.md $APP/Contents/Resources/
cp -R $ROOT/vendor/models $APP/Contents/Resources/models
cp $ROOT/Resources/Info.plist $APP/Contents/Info.plist
if (( $# == 0 )); then
  plutil -replace CFBundleIdentifier -string com.local.mystt.dev $APP/Contents/Info.plist
  plutil -replace CFBundleName -string "MySTT Dev" $APP/Contents/Info.plist
fi
codesign --force --sign "${SIGN_IDENTITY:-MySTT Dev}" $APP
echo $APP

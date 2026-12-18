#!/bin/zsh
set -euo pipefail

ROOT=${0:A:h:h}
APP=/Applications/MySTT.app

(cd $ROOT/core && cargo build --release)
swift build -c release --package-path $ROOT

rm -rf $APP
mkdir -p $APP/Contents/MacOS $APP/Contents/Resources
cp $ROOT/.build/release/MySTT $APP/Contents/MacOS/MySTT
cp $ROOT/Resources/sounds/*.wav $ROOT/Resources/AppIcon.icns $APP/Contents/Resources/
cp $ROOT/Resources/Info.plist $APP/Contents/Info.plist
codesign --force --sign "MySTT Dev" $APP
echo $APP

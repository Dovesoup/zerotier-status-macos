#!/bin/zsh
set -euo pipefail

project_dir=${0:A:h:h}
build_dir="$project_dir/build"
bundle_name="ZeroTier Status.app"
staged_app="$build_dir/$bundle_name"
installed_app="/Applications/$bundle_name"

cd "$project_dir"

swift test
swift build -c release --product ZeroTierStatusApp
bin_dir=$(swift build -c release --show-bin-path)

rm -rf "$staged_app"
mkdir -p "$staged_app/Contents/MacOS" "$staged_app/Contents/Resources"
cp "$bin_dir/ZeroTierStatusApp" "$staged_app/Contents/MacOS/ZeroTierStatusApp"
cp "$project_dir/Resources/Info.plist" "$staged_app/Contents/Info.plist"
chmod 755 "$staged_app/Contents/MacOS/ZeroTierStatusApp"

plutil -lint "$staged_app/Contents/Info.plist"
codesign --force --deep --sign - "$staged_app"
codesign --verify --deep --strict --verbose=2 "$staged_app"

killall ZeroTierStatusApp 2>/dev/null || true
rm -rf "$installed_app"
ditto "$staged_app" "$installed_app"
codesign --verify --deep --strict --verbose=2 "$installed_app"

open -a "$installed_app"

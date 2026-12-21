#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
target=$(basename *.xcodeproj .xcodeproj)
build=$(mktemp -d)
mkdir -p "$build/Payload" IPA-Output
xcodebuild -project "$target.xcodeproj" -scheme "$target" -destination 'generic/platform=iOS' -configuration Release -derivedDataPath "$build/Derived" CODE_SIGNING_ALLOWED=NO 'SWIFT_ACTIVE_COMPILATION_CONDITIONS=$(inherited) COMMUNITY_IPA' build
cp -R "$build/Derived/Build/Products/Release-iphoneos/$target.app" "$build/Payload/"
(cd "$build" && zip -qry "$target.ipa" Payload)
mv "$build/$target.ipa" IPA-Output/
echo "IPA-Output/$target.ipa"

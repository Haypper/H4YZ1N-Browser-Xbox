#!/bin/bash
set -e
cd "$(dirname "$0")"
SDK=$(xcrun --sdk iphoneos --show-sdk-path)
rm -rf Payload H4Better-iOS-unsigned.ipa
mkdir -p Payload/H4Browser.app
swiftc -parse-as-library -sdk "$SDK" -target arm64-apple-ios16.0 -O \
  -framework SwiftUI -framework WebKit -framework UIKit \
  -o Payload/H4Browser.app/H4Browser main.swift
ibtool --compile Payload/H4Browser.app/LaunchScreen.storyboardc LaunchScreen.storyboard
cp Info.plist Payload/H4Browser.app/Info.plist
cp home.html devtools.js better.js identity.js boot.wav click.wav Payload/H4Browser.app/
cp AppIcon*.png Payload/H4Browser.app/
printf 'APPL????' > Payload/H4Browser.app/PkgInfo
zip -r H4Better-iOS-unsigned.ipa Payload
ls -lh H4Better-iOS-unsigned.ipa

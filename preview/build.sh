#!/bin/bash
# build.sh <app>: puts the Finder thumbnail extension inside the app
set -e; T="$1"; cd "$(dirname "$0")"; X="$T/Contents/PlugIns/Onizleme.appex"; mkdir -p "$X/Contents/MacOS"
clang -fobjc-arc -fapplication-extension -O2 -w -framework Cocoa -framework QuickLookThumbnailing -e _NSExtensionMain -o "$X/Contents/MacOS/Onizleme" simge.m
P="$X/Contents/Info.plist"; plutil -create xml1 "$P"
for kv in CFBundleIdentifier=io.github.ygtars.exedock.preview CFBundleName=Onizleme "CFBundleDisplayName=ExeDock icons" CFBundleExecutable=Onizleme CFBundlePackageType=XPC! CFBundleShortVersionString=1.0 CFBundleVersion=1 CFBundleInfoDictionaryVersion=6.0 LSMinimumSystemVersion=12.0; do plutil -insert "${kv%%=*}" -string "${kv#*=}" "$P"; done
plutil -insert CFBundleSupportedPlatforms -json '["MacOSX"]' "$P"
plutil -insert NSExtension -json '{"NSExtensionPointIdentifier":"com.apple.quicklook.thumbnail","NSExtensionPrincipalClass":"Onizleme","NSExtensionAttributes":{"QLSupportedContentTypes":["com.microsoft.windows-executable"],"QLThumbnailMinimumDimension":0}}' "$P"
codesign --force -s - --entitlements yetki.plist "$X"

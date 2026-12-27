#!/bin/bash
# Builds ExeDock.app and makes it the default app for .exe and .msi. BUILD_ONLY=<folder> only builds.
set -e; cd "$(dirname "$0")"; A="/Applications/ExeDock.app"; T=$(mktemp -d)/"ExeDock.app"
osacompile -o "$T" app.applescript
cp exedock.sh password.sh "$T/Contents/Resources/"; cp -R guest "$T/Contents/Resources/"
client/build.sh; cp client/Yuz client/Cekirdek client/Ilerleme "$T/Contents/Resources/"; W="$T/Contents/Resources/Windows Program.app/Contents"; mkdir -p "$W/MacOS" "$W/Resources"; cp client/Yuz "$W/MacOS/"; cp "$T/Contents/Resources/"*let.icns "$W/Resources/simge.icns"
plutil -create xml1 "$W/Info.plist"; for kv in CFBundleIdentifier=io.github.ygtars.exedock.genel "CFBundleName=Windows Program" CFBundleExecutable=Yuz CFBundlePackageType=APPL CFBundleIconFile=simge; do plutil -insert "${kv%%=*}" -string "${kv#*=}" "$W/Info.plist"; done; plutil -insert NSHighResolutionCapable -bool true "$W/Info.plist"
P="$T/Contents/Info.plist"
plutil -replace CFBundleIdentifier -string io.github.ygtars.exedock "$P"
plutil -replace CFBundleDocumentTypes -json '[{"CFBundleTypeName":"Windows program","CFBundleTypeRole":"Viewer","LSHandlerRank":"Owner","LSItemContentTypes":["com.microsoft.windows-executable","io.github.ygtars.exedock.msi"],"CFBundleTypeExtensions":["exe","msi"]}]' "$P"
plutil -replace UTImportedTypeDeclarations -json '[{"UTTypeIdentifier":"io.github.ygtars.exedock.msi","UTTypeDescription":"Windows installer package","UTTypeConformsTo":["public.data"],"UTTypeTagSpecification":{"public.filename-extension":["msi"]}}]' "$P"
codesign --force --deep -s - "$T" 2>/dev/null
preview/build.sh "$T"; codesign --force -s - "$T" 2>/dev/null; codesign -v --deep "$T" # after --deep, which would drop the entitlements of the extension
if [ -n "$BUILD_ONLY" ]; then mkdir -p "$BUILD_ONLY"; rm -rf "$BUILD_ONLY/ExeDock.app"; mv "$T" "$BUILD_ONLY/"; exit; fi
rm -rf "$A"; mv "$T" "$A"
pkill -U "$UID" -f "exedock.sh izle" || true # the old watcher would keep looking for the old version
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$A"
pluginkit -a "$A/Contents/PlugIns/Onizleme.appex"; pluginkit -e use -i io.github.ygtars.exedock.preview
echo "macOS may ask whether .exe and .msi files should open with ExeDock."
swift - "$A" <<'X'
import AppKit
import UniformTypeIdentifiers
let app = URL(fileURLWithPath: CommandLine.arguments[1]); let g = DispatchGroup()
for e in ["exe","msi"] { g.enter(); NSWorkspace.shared.setDefaultApplication(at: app, toOpen: UTType(filenameExtension: e)!) { err in if let err { print(e, err) }; g.leave() } }
while g.wait(timeout: .now()) == .timedOut { RunLoop.main.run(until: Date().addingTimeInterval(0.1)) }
for e in ["exe","msi"] { print(e, NSWorkspace.shared.urlForApplication(toOpen: UTType(filenameExtension: e)!)?.path ?? "yok") }
X

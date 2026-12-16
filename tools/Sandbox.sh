set -euo pipefail
out="$PWD/target/sandbox"
app="$out/spkaloud.app"
mkdir -p "$out"
ditto target/build/spkaloud.app "$app"
identifier=com.spilist.spkaloud.sandbox
plutil -replace CFBundleIdentifier -string "$identifier" "$app/Contents/Info.plist"
entitlements() {
    file=$1
    shift
    plutil -create xml1 "$file"
    for capability in "$@"; do
        /usr/libexec/PlistBuddy -c "Add :com.apple.security.$capability bool true" "$file"
    done
}
entitlements "$out/app.plist" app-sandbox device.audio-input files.user-selected.read-write
entitlements "$out/child.plist" app-sandbox inherit
for tool in spka spka-capture; do
    codesign -f -s - --entitlements "$out/child.plist" -i "$identifier.$tool" "$app/Contents/MacOS/$tool"
done
codesign -f -s - --entitlements "$out/app.plist" "$app"
codesign --verify --deep --strict "$app"
echo "Sandbox signature and entitlements prepared. This does not test the running sandbox."

set -euo pipefail
destination=$1
id=$2
identity=$3
debug=$4
stage=$(mktemp -d target/.bundle.XXXXXX)
trap 'rm -rf "$stage"' EXIT
app="$stage/spkaloud.app"
contents="$app/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources"
cp target/spkaloud.icns "$contents/Resources/"
cp target/release/{spka,spka-capture,spkaloud} "$contents/MacOS/"
cp native/App.plist "$contents/Info.plist"
plutil -replace CFBundleIdentifier -string "$id" "$contents/Info.plist"
if [[ $id == *.dev ]]; then
    plutil -insert CFBundleDisplayName -string "spkaloud Dev" "$contents/Info.plist"
fi
if [[ $debug == 1 ]]; then
    plutil -insert LSEnvironment -json '{"SPKA_DEBUG":"1"}' "$contents/Info.plist"
fi
plutil -insert CFBundleShortVersionString -string "$(target/release/spka --version | cut -d' ' -f2)" "$contents/Info.plist"
if [[ $identity == - ]]; then
    echo "Ad hoc signing. macOS may ask for permissions again after rebuilding."
else
    echo "Signing with a certificate. Approve codesign in Keychain if prompted."
fi
sign() {
    codesign --force --timestamp=none --sign "$identity" "$@" || {
        echo "Signing failed. The existing app was left untouched. If Keychain needs approval, run make in an interactive Mac terminal." >&2
        exit 1
    }
}
sign -i "$id.cli" "$contents/MacOS/spka"
sign -i "$id.capture" "$contents/MacOS/spka-capture"
sign "$app"
bash tools/Publish.sh "$app" "$destination"

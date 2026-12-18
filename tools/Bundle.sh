set -euo pipefail
destination=$1
id=$2
identity=$3
debug=$4
mode=$5
flags=(--timestamp=none)
if [[ $identity == auto ]]; then
    identity=$(/usr/bin/security find-identity -v -p codesigning | awk '/"Apple Development:/ { id=$2; n++ } END { if (n>1) exit 1; print (n ? id : "-") }') || {
        echo "Cannot select one Apple Development identity. Set SIGN_IDENTITY to a certificate fingerprint or - for ad hoc signing." >&2
        exit 1
    }
fi
if [[ $mode == distribution ]]; then
    if [[ ! $identity =~ ^[A-Fa-f0-9]{40}$ ]] || ! security find-identity -v -p codesigning | awk -v id="$identity" 'toupper($2)==toupper(id) && /"Developer ID Application: / {found=1} END {exit !found}'; then
        echo "Distribution requires SIGN_IDENTITY set to a Developer ID Application certificate fingerprint." >&2
        exit 1
    fi
    flags=(--timestamp)
fi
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
version=$(target/release/spka --version | cut -d' ' -f2)
plutil -insert CFBundleShortVersionString -string "${version%%-*}" "$contents/Info.plist"
plutil -insert SpkaVersion -string "$version" "$contents/Info.plist"
if [[ $identity == - ]]; then
    echo "Ad hoc signing. macOS may ask for permissions again after rebuilding."
else
    echo "Signing with a certificate. Approve codesign in Keychain if prompted."
fi
sign() {
    codesign --force "${flags[@]}" --sign "$identity" "$@" || {
        echo "Signing failed. The existing app was left untouched. If Keychain needs approval, run make in an interactive Mac terminal." >&2
        exit 1
    }
}
if [[ $mode == distribution || $mode == hardened ]]; then
    plutil -create xml1 "$stage/audio.plist"
    plutil -insert 'com\.apple\.security\.device\.audio-input' -bool YES "$stage/audio.plist"
    flags+=(--options runtime --entitlements "$stage/audio.plist")
fi
sign -i "$id.cli" "$contents/MacOS/spka"
sign -i "$id.capture" "$contents/MacOS/spka-capture"
sign "$app"
"$contents/MacOS/spka" --version --json >/dev/null
bash tools/Publish.sh "$app" "$destination" "$mode"

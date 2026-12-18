set -euo pipefail
source_app=$1
destination=$2
purpose=$3
parent=$(dirname "$destination")
mkdir -p "$parent"
if [[ -L "$destination" || ( -e "$destination" && ! -x "$destination/Contents/MacOS/spkaloud" ) ]]; then
    echo "Unexpected bundle destination: $destination" >&2
    exit 1
fi
mode=create
if [[ -d "$destination" ]]; then mode=replace; fi
stage=$(mktemp -d "$parent/.spka.XXXXXX")
trap 'rm -rf "$stage"' EXIT
app="$stage/spkaloud.app"
ditto "$source_app" "$app"
codesign --verify --deep --strict "$app"
if [[ -d "$destination" ]] && diff -qr "$app" "$destination" >/dev/null; then
    exit 0
fi
accepts() {
    local requirement
    requirement=$(codesign -d -r- "$1" 2>&1 | sed -n 's/^designated => //p') || return 1
    [[ -n $requirement ]] && codesign --verify -R="$requirement" "$2"
}
if [[ $mode == replace && ( $purpose == install || $purpose == app ) ]]; then
    codesign --verify --deep --strict "$destination"
    for part in "" /Contents/MacOS/spka /Contents/MacOS/spka-capture; do
        old="$destination$part"
        new="$app$part"
        if codesign -dv "$old" 2>&1 | grep -Fx 'Signature=adhoc' >/dev/null; then
            continue
        fi
        if ! accepts "$old" "$new" || ! accepts "$new" "$old"; then
            echo "Signing identity changed for $old. Use the original SIGN_IDENTITY or move the old app before switching." >&2
            exit 1
        fi
    done
fi
target/publish "$app" "$destination" "$mode"

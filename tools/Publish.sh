set -euo pipefail
source_app=$1
destination=$2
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
target/publish "$app" "$destination" "$mode"

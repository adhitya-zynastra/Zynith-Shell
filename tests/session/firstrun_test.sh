#!/usr/bin/env bash
# zynith-firstrun: never touches config.kdl, gives the Zynith session its own zynith.kdl
set -euo pipefail
root=$(cd "$(dirname "$0")/../.." && pwd)
run=$root/packaging/session/zynith-firstrun
export ZYNITH_DEFAULTS_HOME=$root/packaging/defaults/home
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail=0
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }
fresh() { rm -rf "$tmp/h"; mkdir -p "$tmp/h/.config/niri"; export HOME=$tmp/h XDG_STATE_HOME=$tmp/h/.local/state; }
n=$tmp/h/.config/niri

# a new account
fresh; rmdir "$n"
"$run"
check "new account gets zynith.kdl" 'cmp -s "$n/zynith.kdl" "$ZYNITH_DEFAULTS_HOME/.config/niri/zynith.kdl"'
check "new account gets no config.kdl" '[ ! -e "$n/config.kdl" ]'

# someone's own niri setup (plain niri, DMS, ...)
fresh; printf 'spawn-at-startup "dms"\n' > "$n/config.kdl"; cp "$n/config.kdl" "$tmp/mine"
"$run"
check "own config.kdl untouched" 'cmp -s "$n/config.kdl" "$tmp/mine"'
check "own setup gets default zynith.kdl" 'cmp -s "$n/zynith.kdl" "$ZYNITH_DEFAULTS_HOME/.config/niri/zynith.kdl"'

# niri's untouched stock file is no longer moved aside
fresh; printf '// stock\n' > "$n/config.kdl"
"$run"
check "stock config.kdl stays" '[ -f "$n/config.kdl" ] && [ ! -e "$n/config.kdl.niri-default" ]'

# someone who already ran Zynith from config.kdl
fresh; printf 'spawn-at-startup "zynith-ui" "start"\n// tuned\n' > "$n/config.kdl"
"$run"
check "existing Zynith config copied" 'cmp -s "$n/zynith.kdl" "$n/config.kdl"'

# running again changes nothing
printf '// edited\n' >> "$n/zynith.kdl"; cp "$n/zynith.kdl" "$tmp/edited"
"$run"
check "second run keeps edits" 'cmp -s "$n/zynith.kdl" "$tmp/edited"'

# --list writes nothing
fresh; rmdir "$n"
"$run" --list > /dev/null
check "--list writes nothing" '[ ! -e "$n" ] && [ ! -e "$tmp/h/.local" ]'

exit $fail

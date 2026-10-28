#!/usr/bin/env bash
# Zynith.Native's Account against a stand-in AccountsService (mock-accounts.py) on a private session bus: nothing
# here reaches the system bus or any real account. Needs python3-gobject and python3-pillow (for the pictures).
#   ui/tools/tests/run-account-tests.sh
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
ui="$here/../.."
plugin="${ZYNITH_NATIVE_BUILD:-$ui/../build/ui-native}/qml"
scratch="$(mktemp -d /tmp/zynith-account-test.XXXXXX)"
trap 'rm -rf "$scratch"' EXIT
export here plugin scratch
mkdir -p "$scratch/pictures" "$scratch/state" "$scratch/cache"

python3 - "$scratch/pictures" <<'PY'
import os, random, sys
from PIL import Image
d = sys.argv[1]
random.seed(7)
# a large photo-like picture: noise survives PNG badly, so it must arrive as a JPEG under the 1 MiB limit
big = Image.effect_noise((4000, 3000), 80).convert("RGB")
big.save(os.path.join(d, "big.jpg"), quality=95)
Image.new("RGB", (640, 480), (40, 90, 200)).save(os.path.join(d, "wide.png"))
Image.new("RGB", (16, 16), (200, 40, 40)).save(os.path.join(d, "tiny.png"))
with open(os.path.join(d, "fake.png"), "w") as f:
    f.write("not a picture\n")
open(os.path.join(d, "empty.png"), "w").close()
PY

run() {
    QT_QPA_PLATFORM=offscreen XDG_CACHE_HOME="$scratch/cache" ZYNITH_ACCOUNTS_BUS=session \
        ZYNITH_TEST_SCRATCH="$scratch" QML_XHR_ALLOW_FILE_READ=1 QML_XHR_ALLOW_FILE_WRITE=1 \
        /usr/lib64/qt6/bin/qmltestrunner -import "$plugin" -input "$here/tst_account.qml" -o -,txt
}

status=0
# with the service
dbus-run-session -- bash -c '
    python3 "$1" "$2/state" & mock=$!
    for _ in $(seq 50); do [ -e "$2/state/ready" ] && break; sleep 0.1; done
    shift 2
    "$@"; s=$?
    kill $mock
    exit $s' _ "$here/mock-accounts.py" "$scratch" bash -c "$(declare -f run); run" || status=1
# without it
ZYNITH_TEST_NO_SERVICE=1 dbus-run-session -- bash -c "$(declare -f run); run" || status=1

# a prepared picture never outlives its call
if ls "$scratch/cache/zynith/"account-picture-* >/dev/null 2>&1; then
    echo "FAIL: prepared pictures left in the cache:"; ls -l "$scratch/cache/zynith/"
    status=1
fi
exit $status

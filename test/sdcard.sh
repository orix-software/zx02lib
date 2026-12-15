#!/bin/bash
# Install the tests on the sdcard of Oricutron, wait for them, check the results.
#   test/sdcard.sh prepare <sdcard folder>
#   test/sdcard.sh wait    <sdcard folder> [timeout in s, default 120]
#   test/sdcard.sh check   <sdcard folder>     (exit 1 if a test failed)
# Used by run_oricutron.sh (local) and by the GitHub action.
#
# Needs dzx02test/build/dzx02t (build.sh) and data/ (make_data.sh).
# - The CH376 emulation opens the names given by the kernel, in upper case :
#   on Linux the files of the sdcard must be in upper case.
# - The kernel limits a command line to 37 chars : short names, run from /ZX02T,
#   dzx02t in /BIN.
# - /etc/autoboot is saved by prepare and restored by check.
set -e
cd "$(dirname "$0")"

ACTION=$1
SD=${2:?usage: $0 prepare|wait|check <sdcard folder>}

# Test name, short name on the sdcard, expected return code
TESTS="tsmall:S:0 t512:M:0 trun:R:0 treal:L:0 tfar:F:5 ttrunc:T:3 nofile:N:1"

# etc/ or ETC/, bin/ or BIN/ : keep the existing folder
find_dir() {
    local d
    d=$(ls "$SD" | grep -i -x "$1" | head -1)
    echo "$SD/${d:-$1}"
}
ETC=$(find_dir ETC)
BIN=$(find_dir BIN)
AUTOBOOT=$ETC/$(ls "$ETC" 2>/dev/null | grep -i -x AUTOBOOT | head -1)
[ "$AUTOBOOT" = "$ETC/" ] && AUTOBOOT=$ETC/AUTOBOOT
DIR=$SD/ZX02T

case $ACTION in
prepare)
    mkdir -p "$ETC" "$BIN"
    rm -rf "$DIR"
    mkdir -p "$DIR"
    cp dzx02test/build/dzx02t "$BIN/DZX02T"
    if [ -f "$AUTOBOOT" ]; then cp "$AUTOBOOT" autoboot.saved; fi
    {
        echo "#!/bin/submit"
        echo "cd /zx02t"
        for t in $TESTS; do
            IFS=: read -r name short code <<< "$t"
            [ -f data/$name.zx2 ] && cp data/$name.zx2 "$DIR/$short.ZX2"
            echo "dzx02t $short.zx2 $short.out $short.ret"
        done
        echo "touch done"
    } > "$AUTOBOOT"
    echo "Tests installed in $SD"
    ;;
wait)
    TIMEOUT=${3:-120}
    for ((i = 0; i < TIMEOUT; i++)); do
        [ -e "$DIR/DONE" ] && { echo "Tests done in ${i}s"; exit 0; }
        sleep 1
    done
    echo "Timeout : $DIR/DONE not created"
    ls -l "$DIR"
    exit 1
    ;;
check)
    FAILED=0
    for t in $TESTS; do
        IFS=: read -r name short code <<< "$t"
        got=$(cat "$DIR/$short.RET" 2>/dev/null || echo "none")
        status="OK"
        [ "$got" = "$code" ] || status="FAILED (return code $got, expected $code)"
        if [ "$code" = "0" ] && [ "$status" = "OK" ] && ! cmp -s data/$name.bin "$DIR/$short.OUT"; then
            status="FAILED (output differs from data/$name.bin)"
        fi
        [ "$status" = "OK" ] || FAILED=1
        echo "$name : $status"
    done
    if [ $FAILED = 1 ]; then echo "Content of $DIR :"; ls -l "$DIR"; fi
    if [ -f autoboot.saved ]; then cp autoboot.saved "$AUTOBOOT" && rm autoboot.saved; else rm -f "$AUTOBOOT"; fi
    rm -f "$BIN/DZX02T"
    rm -rf "$DIR"
    exit $FAILED
    ;;
*)
    echo "usage: $0 prepare|wait|check <sdcard folder>"
    exit 1
    ;;
esac

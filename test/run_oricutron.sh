#!/bin/bash
# Run the tests in a local Oricutron, then check the results.
#   test/run_oricutron.sh <oricutron folder>
# Needs dzx02test/build/dzx02t (build.sh) and data/ (make_data.sh).
# Oricutron is started in the background and stopped at the end.
set -e
cd "$(dirname "$0")"
EMU=$(realpath "${1:?usage: $0 <oricutron folder>}")
bash ./sdcard.sh prepare "$EMU/sdcard"
(cd "$EMU" && exec ./oricutron > /dev/null 2>&1) &
PID=$!
RESULT=0
bash ./sdcard.sh wait "$EMU/sdcard" 120 || RESULT=1
kill $PID 2>/dev/null || true
bash ./sdcard.sh check "$EMU/sdcard" || RESULT=1
exit $RESULT

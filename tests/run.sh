#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-only WITH LicenseRef-gBASIC-exception
# Run every golden test: a .bas beside a .out holding its exact stdout.
# Windows are built offscreen, so no display is needed. No test touches the
# network or a model.
set -u
cd "$(dirname "$0")/.." || exit 2
export QT_QPA_PLATFORM=offscreen
pass=0
fail=0
for out in tests/*.out spikes/window.out; do
    bas="${out%.out}.bas"
    [ -f "$bas" ] || continue
    if got=$(timeout 60 gbasic "$bas" 2>/dev/null) && [ "$got" = "$(cat "$out")" ]; then
        pass=$((pass + 1))
    else
        fail=$((fail + 1))
        echo "FAIL $bas"
        printf '%s\n' "$got" | diff "$out" - | head -20
    fi
done
# The application's own drive-through: its window lives in the program file
# (a library cannot declare a reachable window), so it tests itself.
if got=$(timeout 60 gbasic src/scifi_writer.bas --self-test 2>/dev/null) && [ "$got" = "$(cat tests/app.out)" ]; then
    pass=$((pass + 1))
else
    fail=$((fail + 1))
    echo "FAIL src/scifi_writer.bas --self-test"
    printf '%s\n' "$got" | diff tests/app.out - | head -20
fi
echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]

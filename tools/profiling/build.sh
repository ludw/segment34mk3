#!/usr/bin/env bash
# Build the watchface for profiling.
#
#   build.sh <out dir> [options] [device...]        default devices: fenix7 fenix847mm
#
#   --ref <git ref>   build that commit instead of the working tree (e.g. origin/main)
#   --release         release build (-r); prints code and data size
#   --test            include the (:test) functions (run with: sim.sh test)
#   --profile         profiler build (-k, for sim.sh profile)
#   --diag <mode>     throwaway variant for sim.sh diag, with seconds always shown:
#                       seconds  the normal onPartialUpdate
#                       full     onPartialUpdate does a whole full update instead
#                       minute   same, plus the once-a-minute slow path
#   --all             every device in manifest.xml
set -u
. "$(dirname "$0")/env.sh"
usage() { sed -n '2,15p' "$0"; exit 2; }
[ $# -ge 1 ] && [ "${1#-}" = "$1" ] || usage
mkdir -p "$1"; OUT=$(cd "$1" && pwd); shift
REF= DIAG= ALL= FLAGS=() DEVICES=()
while [ $# -gt 0 ]; do
    case "$1" in
        --ref) REF=$2; shift ;;
        --diag) DIAG=$2; shift ;;
        --release) FLAGS+=(-r --build-stats 0) ;;
        --test) FLAGS+=(-t) ;;
        --profile) FLAGS+=(-k) ;;
        --all) ALL=1 ;;
        -*) usage ;;
        *) DEVICES+=("$1") ;;
    esac
    shift
done
[ -n "$ALL" ] && DEVICES=($(grep -o 'iq:product id="[^"]*"' "$REPO/manifest.xml" | cut -d'"' -f2))
[ ${#DEVICES[@]} -gt 0 ] || DEVICES=(fenix7 fenix847mm)
[ -f "$SDK/bin/monkeybrains.jar" ] || { echo "no SDK at $SDK (see README.md)" >&2; exit 1; }
[ -f "$DEV_KEY" ] || { echo "no developer key at $DEV_KEY (see README.md)" >&2; exit 1; }

SRC=$REPO
if [ -n "$REF" ] || [ -n "$DIAG" ]; then
    SRC=$(mktemp -d); trap 'rm -rf "$SRC"' EXIT
    if [ -n "$REF" ]; then
        git -C "$REPO" archive "$REF" | tar -x -C "$SRC" || exit 1
    else
        cp -R "$REPO"/manifest.xml "$REPO"/monkey.jungle "$REPO"/source "$REPO"/resources* "$SRC"/
    fi
fi
[ -n "$DIAG" ] && { python3 -I "$PROFILING/patch_diag.py" "$SRC" "$DIAG" || exit 1; }

one() {  # <device>
    local log
    log=$(cd "$SRC" && monkeyc -o "$OUT/$1.prg" -f monkey.jungle -y "$DEV_KEY" -d "$1" "${FLAGS[@]+"${FLAGS[@]}"}" 2>&1)
    if grep -q "BUILD SUCCESSFUL" <<<"$log"; then
        echo "ok   $1"
        sed -n '/Foreground:/,/Total:/p' <<<"$log" | sed 's/^ */       /'    # --release only
    else
        echo "FAIL $1"; grep -E "ERROR" <<<"$log" | head -5; return 1
    fi
}

# Builds run JOBS at a time. Parallel builds of one tree occasionally crash the compiler
# ("A critical error has occurred"), so whatever fails is built once more on its own.
JOBS=${JOBS:-3}
failed=$(mktemp); running=0
for d in "${DEVICES[@]}"; do
    { one "$d" || echo "$d" >>"$failed"; } &
    running=$((running + 1))
    [ $running -lt "$JOBS" ] || { wait -n; running=$((running - 1)); }
done
wait
status=0
for d in $(cat "$failed"); do echo "retrying $d alone"; one "$d" || status=1; done
rm -f "$failed"
exit $status

#!/usr/bin/env bash
# Drive the Connect IQ simulator on a private virtual display (Linux only).
#
#   sim.sh start | stop
#   sim.sh load <prg> <device> [seconds]     load an app with its default settings
#   sim.sh test <test prg> <device>          run the (:test) functions
#   sim.sh shot <out.png>                    screenshot of the whole display
#   sim.sh lowpower                          switch the display mode (after load)
#   sim.sh diag <prg> <device> <out.png>     Watchface Diagnostics in low power mode
#   sim.sh profile <prg> <device> <seconds> <out.PRF>    needs a --profile build
set -u
. "$(dirname "$0")/env.sh"
export DISPLAY=${CIQ_DISPLAY:-:99}
export HOME="$CIQ_HOME"
export XDG_RUNTIME_DIR="$CIQ_WORK/run/xdg"
RUN="$CIQ_WORK/run"
APPS=/tmp/com.garmin.connectiq/GARMIN/APPS    # the simulator's virtual device storage
mkdir -p "$RUN"; mkdir -p -m 700 "$XDG_RUNTIME_DIR"

start_bg() {  # <name> <command...>: run detached, as its own process group
    local name=$1; shift
    setsid nohup "$@" >"$RUN/$name.log" 2>&1 &
    echo $! > "$RUN/$name.pid"
}

stop_bg() {  # <name> <process name>: stop only the group that start_bg started
    [ -f "$RUN/$1.pid" ] || return 0
    local pid i; pid=$(cat "$RUN/$1.pid")
    rm -f "$RUN/$1.pid"
    case "$(ps -p "$pid" -o comm= 2>/dev/null)" in *"$2"*) ;; *) return 0 ;; esac    # stale pid file
    kill -- "-$pid" 2>/dev/null
    for i in $(seq 50); do pgrep -g "$pid" >/dev/null || return 0; sleep 0.2; done
}

window() { xdotool search --onlyvisible --name "$1" 2>/dev/null | head -1; }

wait_for_window() {  # <name regex> <seconds>
    local i
    for i in $(seq "$2"); do [ -n "$(window "$1")" ] && return 0; sleep 1; done
    echo "no window matching '$1'" >&2; return 1
}

start() {
    if ! xdpyinfo >/dev/null 2>&1; then
        start_bg xvfb Xvfb "$DISPLAY" -screen 0 1600x1200x24; sleep 1
        start_bg openbox openbox; sleep 1
    fi
    if [ -z "$(window '^CIQ Simulator')" ]; then
        start_bg simulator "$SDK/bin/simulator"
        wait_for_window '^CIQ Simulator' 30 || { echo "see $RUN/simulator.log" >&2; exit 1; }
        sleep 2
    fi
}

stop() {
    stop_bg monkeydo timeout
    stop_bg simulator simulator
    sleep 1
    stop_bg openbox openbox
    stop_bg xvfb Xvfb
}

monkeydo() {  # <prg> <device> [-t]
    java -Duser.home="$CIQ_HOME" -classpath "$SDK/bin/monkeybrains.jar" \
        com.garmin.monkeybrains.monkeydodeux.MonkeyDoDeux -f "$1" -d "$2" -s "$SDK/bin/shell" "${@:3}"
}

load() {  # <prg> <device> [seconds monkeydo stays attached]
    stop_bg monkeydo timeout
    stop_bg simulator simulator; sleep 1
    rm -f "$APPS"/SETTINGS/*.SET    # saved settings would override the build's defaults
    start
    start_bg monkeydo timeout "${3:-600}" java -Duser.home="$CIQ_HOME" -classpath "$SDK/bin/monkeybrains.jar" \
        com.garmin.monkeybrains.monkeydodeux.MonkeyDoDeux -f "$(realpath "$1")" -d "$2" -s "$SDK/bin/shell"
    sleep 20
}

shot() { import -window root "$1"; }

sim_key() {  # <key>... : send keys to the simulator
    local k
    for k in "$@"; do xdotool key "$k"; sleep 0.5; done
}

lowpower() {
    # Settings menu, then by keyboard: End lands on "Trigger Goal", two up is "Display Mode",
    # and the entry below "High Power" is Always-Active (MIP) or Always-On (AMOLED).
    xdotool mousemove --window "$(window '^CIQ Simulator')" 70 12 click 1; sleep 1
    sim_key End Up Up Right Down Return
}

diag() {  # <prg> <device> <out.png>
    load "$1" "$2"
    lowpower; sleep 2
    sim_key ctrl+w
    wait_for_window 'Diagnostics' 10 || exit 1
    sleep "${DIAG_WAIT:-85}"    # the numbers stay at zero until the app has run for a while
    import -window "$(window 'Diagnostics')" "$3"
}

profile() {  # <prg> <device> <seconds> <out.PRF>
    rm -f "$APPS"/LOGS/*.PRF
    load "$1" "$2" $(($3 + 30))
    sleep "$3"
    local log
    log=$(ls -t "$APPS"/LOGS/*.PRF 2>/dev/null | grep -v -- '-BG' | head -1)
    [ -n "$log" ] || { echo "no profiler log: was it built with --profile?" >&2; exit 1; }
    cp "$log" "$4"
}

cmd=${1:-}; shift || true
case "$cmd" in
    start) start ;;
    stop) stop ;;
    load) load "$@" ;;
    test) start; monkeydo "$(realpath "$1")" "$2" -t ;;
    shot) shot "$1" ;;
    lowpower) lowpower ;;
    diag) diag "$@" ;;
    profile) profile "$@" ;;
    *) sed -n '2,11p' "$0"; exit 2 ;;
esac

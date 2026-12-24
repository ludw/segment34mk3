#!/usr/bin/env bash
# One-time setup for the profiling scripts.
#
#   setup.sh [device.zip | device folder]...
#
# Installs the Linux packages the headless simulator needs (apt, as root or with sudo), downloads
# the SDK, creates a throwaway developer key, copies in the device files you pass and writes
# compile-only definitions for the other manifest devices.
#
# Device files are not downloadable without a Garmin login. Get them with the SDK Manager on your
# own computer and zip the folders from ConnectIQ/Devices/ (e.g. fenix7, fenix847mm). They are
# Garmin's: never commit them.
set -eu
. "$(dirname "$0")/env.sh"
SDK_ZIP=${CIQ_SDK_ZIP:-connectiq-sdk-lin-9.3.1-2026-12-07-7ab200325.zip}   # newer: see sdks.json below
SDK_URL=https://developer.garmin.com/downloads/connect-iq/sdks    # sdks.json there lists versions
mkdir -p "$CIQ_WORK/home/.Garmin/ConnectIQ/Devices"

if command -v apt-get >/dev/null; then
    packages="libwebkit2gtk-4.1-0 libjavascriptcoregtk-4.1-0 libsoup-3.0-0 libsecret-1-0 xvfb xdotool
              imagemagick x11-utils openbox dbus-x11 at-spi2-core unzip curl openssl procps python3"
    command -v java >/dev/null || packages="$packages default-jre-headless"
    missing=
    for p in $packages; do dpkg -s "$p" >/dev/null 2>&1 || missing="$missing $p"; done
    if [ -n "$missing" ]; then
        sudo=; [ "$(id -u)" = 0 ] || sudo=sudo
        $sudo apt-get update -qq || true    # a broken third-party source must not stop the install
        $sudo apt-get install -y -qq $missing
    fi
else
    echo "no apt-get: install Java, Xvfb, openbox, xdotool, ImageMagick and the simulator's GTK/WebKit libraries yourself"
fi

if [ ! -f "$SDK/bin/monkeybrains.jar" ]; then
    echo "downloading $SDK_ZIP"
    curl -fsSL --retry 3 -o "$CIQ_WORK/sdk.zip" "$SDK_URL/$SDK_ZIP"
    mkdir -p "$SDK"
    unzip -q -o "$CIQ_WORK/sdk.zip" -d "$SDK"
    rm "$CIQ_WORK/sdk.zip"
    chmod +x "$SDK"/bin/simulator "$SDK"/bin/shell
fi

if [ ! -f "$DEV_KEY" ]; then
    openssl genrsa 4096 2>/dev/null | openssl pkcs8 -topk8 -nocrypt -outform DER -out "$DEV_KEY"
fi

devices="$CIQ_WORK/home/.Garmin/ConnectIQ/Devices"
for src in "$@"; do
    tmp=$(mktemp -d)
    if [ -d "$src" ]; then cp -R "$src" "$tmp/"; else unzip -q "$src" -d "$tmp"; fi
    found=0
    while IFS= read -r json; do
        id=$(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["deviceId"])' "$json")
        case "$id" in *[!a-z0-9_]*|"") echo "odd device id in $src, skipped" >&2; continue ;; esac
        rm -rf "${devices:?}/$id"
        cp -R "$(dirname "$json")" "$devices/$id"
        echo "device $id"; found=1
    done < <(find "$tmp" -name compiler.json)
    rm -rf "$tmp"
    [ $found = 1 ] || { echo "no device (compiler.json) in $src" >&2; exit 1; }
done

echo "real device files (usable in the simulator):"
for d in "$devices"/*/; do [ -f "$d/simulator.json" ] && echo "  $(basename "$d")"; done
python3 -I "$PROFILING/gen_devices.py" "$SDK/bin/monkeybrains.jar" "$REPO/manifest.xml" "$devices"
echo "ready: work folder $CIQ_WORK"

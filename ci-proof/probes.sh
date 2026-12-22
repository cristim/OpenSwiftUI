#!/bin/bash
# Builds and runs the SwiftUI behaviour probes against the SDK and runtime of this Mac.
# Usage: probes.sh <work dir>. Results land in <work dir>/out.
set -uo pipefail

src=$(cd "$(dirname "$0")" && pwd)
work=$1
out="$work/out"
mkdir -p "$out"
ulimit -c 0
target=arm64-apple-macosx14.0
failed=0

{ sw_vers; xcodebuild -version; swiftc --version; } 2>&1 | tee "$out/environment.log"

make_app() { # name, extra swiftc flags
    local name=$1
    shift
    local app="$work/$name.app/Contents"
    mkdir -p "$app/MacOS"
    cat > "$app/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleExecutable</key><string>$name</string>
  <key>CFBundleIdentifier</key><string>org.darlinghq.probe.$name</string>
  <key>CFBundleName</key><string>$name</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>NSPrincipalClass</key><string>NSApplication</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
</dict></plist>
PLIST
    swiftc -parse-as-library -O -target "$target" "$@" "$src/fb1.swift" -o "$app/MacOS/$name"
}

run() { # log name, executable, arguments
    local name=$1 exe=$2
    shift 2
    local log="$out/$name.log" status=0 pid
    echo "=== $name"
    "$exe" "$@" > "$log" 2>&1 &
    pid=$!
    wait "$pid" || status=$?
    echo "exit status $status (above 128: killed by signal $((status - 128)) when trapped)" >> "$log"
    cat "$log"
    sleep 2
    /usr/bin/log show --last 3m --info --debug --style compact \
        --predicate "processID == $pid" > "$out/$name.unified.log" 2>&1
    echo "--- unified log, SwiftUI, errors and faults ($name)"
    /usr/bin/log show --last 3m --info --debug --style compact \
        --predicate "processID == $pid AND (subsystem BEGINSWITH 'com.apple.SwiftUI' OR subsystem == 'com.apple.runtime-issues' OR sender == 'SwiftUI' OR messageType == error OR messageType == fault)" \
        2>&1 | head -n 80
}

appargs=(-ApplePersistenceIgnoreState YES -NSQuitAlwaysKeepsWindows NO)

if make_app fb1; then
    for scenario in unknown-id wrong-value-type value-for-plain-group values nil-value-twice plain-twice solo-twice hosted; do
        run "fb1-$scenario" "$work/fb1.app/Contents/MacOS/fb1" "$scenario" "${appargs[@]}"
    done
else
    echo "FAIL: fb1 did not compile"
    failed=1
fi
if make_app fb1appkit -D APPKIT_ONLY; then
    run fb1-appkit-only "$work/fb1appkit.app/Contents/MacOS/fb1appkit" appkit "${appargs[@]}"
else
    echo "FAIL: fb1 (AppKit only) did not compile"
    failed=1
fi

if swiftc -O -target "$target" "$src/fb2.swift" -o "$work/fb2"; then
    run fb2-table "$work/fb2"
    run fb2-setter "$work/fb2" set
    grep -q '^DONE: G-FB2' "$out/fb2-table.log" || { echo "FAIL: fb2 table did not finish"; failed=1; }
else
    echo "FAIL: fb2 did not compile"
    failed=1
fi

# Traps and watchdog exits inside a probe are results; only missing builds or a missing table fail the job.
exit "$failed"

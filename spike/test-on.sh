#!/bin/bash
# M25 S2.1 round 5. The products come from Xcode 27.2. Create a device on $RUNTIME, run the suite
# in passes, and sample the process when it goes quiet.
mkdir -p build/samples build/crashes
UDID="$(xcrun simctl create "Soundpost-CI-$IOS" "$DEVICE" "$RUNTIME")" || { echo "RESULT create rc=1"; exit 1; }
echo "created $UDID"; sysctl -n hw.ncpu hw.memsize; s=$(date +%s)
xcrun simctl bootstatus "$UDID" -b | tail -3; echo "RESULT boot rc=${PIPESTATUS[0]} seconds=$(( $(date +%s) - s ))"
sw_vers -productVersion; xcodebuild -version | tr '\n' ' '; echo

# run <name> <max seconds> <xcodebuild args…>
run() {
  local name=$1 max=$2; shift 2
  local log="build/$name.log" s; s=$(date +%s)
  xcodebuild test-without-building -xctestrun "$XCTESTRUN" -destination "platform=iOS Simulator,id=$UDID" \
    -derivedDataPath "$RUNNER_TEMP/dd" -resultBundlePath "build/$name.xcresult" -collect-test-diagnostics never "$@" > "$log" 2>&1 &
  local xb=$! size=0 last quiet=0 n=0; last=$(date +%s)
  while kill -0 $xb 2>/dev/null; do
    sleep 5
    local now; now=$(stat -f %z "$log")
    if [ "$now" != "$size" ]; then size=$now; last=$(date +%s); fi
    quiet=$(( $(date +%s) - last ))
    # Two samples a minute apart tell a deadlock (same stacks) from slow work.
    if { [ $n = 0 ] && [ $quiet -ge 120 ]; } || { [ $n = 1 ] && [ $quiet -ge 180 ]; }; then
      n=$((n+1)); local p; p=$(pgrep -x Soundpost | tail -1)
      echo "quiet ${quiet}s, sampling pid ${p:-none}; $(uptime)"
      ps -Ao pid,pcpu,state,etime,comm | sort -k2 -rn | head -8
      [ -n "$p" ] && sudo sample "$p" 5 -file "build/samples/$name-$n.txt" > /dev/null 2>&1
    fi
    if [ $quiet -ge 300 ] || [ $(( $(date +%s) - s )) -ge "$max" ]; then
      echo "RESULT $name stopped quiet=${quiet}s total=$(( $(date +%s) - s ))s"; kill $xb; sleep 5; kill -9 $xb 2>/dev/null; pkill -9 -x Soundpost; break
    fi
  done
  wait $xb; echo "RESULT $name rc=$? seconds=$(( $(date +%s) - s ))"
  grep -E 'Test run with [0-9]+ tests?' "$log" || echo "$name: NO 'Test run with' line"
  sed -n '/^Failing tests:/,/^$/p' "$log"; grep -E '^✘|video export (started|finished|failed)' "$log" | cut -c1-300 | head -60
}
V=SoundpostTests/VideoExporterTests
# Which set of testing frameworks works: the first that runs any test.
for v in a b; do
  XCTESTRUN="$PRODUCTS/$v.xctestrun"; run hello-$v 600 -only-testing:SoundpostTests/WaveformGeometryTests
  grep -qE 'Test run with [1-9][0-9]* tests?' build/hello-$v.log && { echo "RESULT frameworks $v"; break; }
  grep -m2 -E 'Symbol not found|encountered an error|error:' build/hello-$v.log | cut -c1-600
done
run one 900 -only-testing:"$V/exportProducesOneH264VideoTrackAndOneAudioTrack()"
run video-serial 1200 -parallel-testing-enabled NO -only-testing:"$V"
run full 1800
run full-serial 1800 -parallel-testing-enabled NO
find ~/Library/Logs/DiagnosticReports -name '*.ips' -newer spike/test-on.sh -exec cp {} build/crashes/ \; 2>/dev/null; ls -l build/crashes build/samples
grep -q "\*\* TEST EXECUTE SUCCEEDED \*\*" build/full.log

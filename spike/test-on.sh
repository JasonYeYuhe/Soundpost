#!/bin/bash
# M25 S2.1 round 3. Products are already built. Create a device on $RUNTIME, wait until
# xcodebuild can see it, run the suite in passes, and sample the process when it goes quiet.
mkdir -p build/samples build/crashes
UDID="$(xcrun simctl create "Soundpost-CI-$IOS" "$DEVICE" "$RUNTIME")" || { echo "RESULT create rc=1"; exit 1; }
echo "created $UDID"; sysctl -n hw.ncpu hw.memsize; s=$(date +%s)
xcrun simctl bootstatus "$UDID" -b | tail -3; echo "RESULT boot rc=${PIPESTATUS[0]} seconds=$(( $(date +%s) - s ))"
source scripts/lib/build_cache.sh; local_build_args "$PWD"
XCTESTRUN="$(ls "$DD"/Build/Products/*.xctestrun | head -1)"; echo "xctestrun $XCTESTRUN"
s=$(date +%s); seen=0
for i in $(seq 1 10); do
  xcodebuild -project Soundpost.xcodeproj -scheme Soundpost -showdestinations ${LOCAL_BUILD_ARGS[@]+"${LOCAL_BUILD_ARGS[@]}"} > build/dest-$i.log 2>&1
  if grep -q "$UDID" build/dest-$i.log; then seen=1; break; fi
  echo "attempt $i: not listed ($(grep -c 'iOS Simulator' build/dest-$i.log) simulator lines) $(uptime)"; sleep 20
done
echo "RESULT visible=$seen attempts=$i seconds=$(( $(date +%s) - s ))"

# run <name> <max seconds> <xcodebuild args…>
run() {
  local name=$1 max=$2; shift 2
  local log="build/$name.log" s; s=$(date +%s)
  xcodebuild test-without-building -xctestrun "$XCTESTRUN" -destination "platform=iOS Simulator,id=$UDID" \
    -derivedDataPath "$DD" -resultBundlePath "build/$name.xcresult" -collect-test-diagnostics never "$@" > "$log" 2>&1 &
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
run one 900 -only-testing:"$V/exportProducesOneH264VideoTrackAndOneAudioTrack()"
run video-serial 1200 -parallel-testing-enabled NO -only-testing:"$V"
run full 1800
run full-serial 1800 -parallel-testing-enabled NO
find ~/Library/Logs/DiagnosticReports -name '*.ips' -newer spike/test-on.sh -exec cp {} build/crashes/ \; 2>/dev/null; ls -l build/crashes build/samples
grep -q "\*\* TEST EXECUTE SUCCEEDED \*\*" build/full.log

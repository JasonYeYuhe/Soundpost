#!/bin/bash
# Create a device on $RUNTIME, run the suite as ci.yml does, print what §13 needs.
mkdir -p build
UDID="$(xcrun simctl create "Soundpost-CI-$IOS" "$DEVICE" "$RUNTIME")" || { echo "RESULT create rc=1"; exit 1; }
echo "created $UDID"; s=$(date +%s)
xcrun simctl bootstatus "$UDID" -b | tail -3; echo "RESULT boot rc=${PIPESTATUS[0]} seconds=$(( $(date +%s) - s ))"
source scripts/lib/build_cache.sh; local_build_args "$PWD"; s=$(date +%s)
xcodebuild test -project Soundpost.xcodeproj -scheme Soundpost -destination "platform=iOS Simulator,id=$UDID" \
  -resultBundlePath build/old-ios.xcresult CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="-" \
  PROVISIONING_PROFILE_SPECIFIER="" DEVELOPMENT_TEAM="" ${LOCAL_BUILD_ARGS[@]+"${LOCAL_BUILD_ARGS[@]}"} > build/xcodebuild.log 2>&1
echo "RESULT xcodebuild rc=$? seconds=$(( $(date +%s) - s ))"
tail -25 build/xcodebuild.log
echo "── counts"; grep -E 'Test run with [0-9]+ tests?' build/xcodebuild.log || echo "NO 'Test run with' line"
echo "── Failing tests"; sed -n '/^Failing tests:/,/^$/p' build/xcodebuild.log
echo "── Swift Testing failures"; grep -E '^✘' build/xcodebuild.log | head -80
mkdir -p build/crashes; find ~/Library/Logs/DiagnosticReports -name '*.ips' -newer spike/test-on.sh -exec cp {} build/crashes/ \; 2>/dev/null; ls -l build/crashes
grep -q "\*\* TEST SUCCEEDED \*\*" build/xcodebuild.log

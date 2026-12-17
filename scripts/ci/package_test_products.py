#!/usr/bin/env python3
"""Pack `xcodebuild build-for-testing` products so an OLDER Xcode can run them (M25 §4B).

    package_test_products.py PRODUCTS_DIR PLATFORM_DEVELOPER_DIR OUT.tgz

The suite for iOS 18.5 is built by the release Xcode, which GitHub's images cannot pair with
an iOS 18 runtime, and run on an image whose own Xcode is older. That Xcode's Testing.framework
lacks symbols the tests were compiled against, so the building Xcode's testing frameworks travel
with the products and are searched first. XCTest goes too: with Swift Testing alone the test
process aborted on iOS 17.5 and never started on 18.5 (M25 §13 S2).

A tarball, because an artifact zip drops the executable bits.
"""
import glob
import os
import plistlib
import shutil
import sys
import tarfile

CARRIED = ("Library/Frameworks/Testing.framework", "Library/Frameworks/_Testing_*.framework",
           "Library/Frameworks/XC*.framework", "Library/PrivateFrameworks/XCT*.framework",
           "usr/lib/lib_TestingInterop.dylib", "usr/lib/libXCTestSwiftSupport.dylib")
FOLDER = "TestingFrameworks"


def main(products, platform, out):
    runs = glob.glob(os.path.join(products, "*.xctestrun"))
    if len(runs) != 1:
        sys.exit(f"expected one .xctestrun in {products}, found {len(runs)}")
    carried = os.path.join(products, FOLDER)
    os.makedirs(carried)
    for pattern in CARRIED:
        found = glob.glob(os.path.join(platform, pattern))
        if not found:
            sys.exit(f"nothing matches {pattern} in {platform} — the tests would load the runner's own")
        for path in found:
            target = os.path.join(carried, os.path.basename(path))
            if os.path.isdir(path):
                shutil.copytree(path, target, symlinks=True)
            else:
                shutil.copy2(path, target)

    with open(runs[0], "rb") as f:
        run = plistlib.load(f)
    targets = [t for t in run.values() if isinstance(t, dict) and "TestBundlePath" in t]
    if not targets:
        sys.exit(f"no test target in {runs[0]}")
    for target in targets:
        env = target["TestingEnvironmentVariables"]
        for key in ("DYLD_FRAMEWORK_PATH", "DYLD_LIBRARY_PATH"):
            env[key] = f"__TESTROOT__/{FOLDER}:{env[key]}"
    with open(runs[0], "wb") as f:
        plistlib.dump(run, f)

    with tarfile.open(out, "w:gz") as tar:
        for name in (os.path.basename(runs[0]), FOLDER, "Debug-iphonesimulator"):
            tar.add(os.path.join(products, name), name)


if __name__ == "__main__":
    main(*sys.argv[1:])

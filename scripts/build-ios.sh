#!/usr/bin/env bash

set -euo pipefail

: "${DELEARNER_QT_ROOT:?Set DELEARNER_QT_ROOT to the official Qt installation root.}"
: "${DELEARNER_IOS_SIM_BUILD:?Set DELEARNER_IOS_SIM_BUILD to a new simulator build directory.}"
: "${DELEARNER_IOS_DEVICE_BUILD:?Set DELEARNER_IOS_DEVICE_BUILD to a new device build directory.}"

qt_cmake="$DELEARNER_QT_ROOT/6.8.3/ios/bin/qt-cmake"
qtpaths="$DELEARNER_QT_ROOT/6.8.3/ios/bin/qtpaths"
cmake_bin="${DELEARNER_CMAKE:-cmake}"
xcodebuild_bin="${DELEARNER_XCODEBUILD:-xcodebuild}"
simulator_name="${DELEARNER_IOS_SIMULATOR:-iPhone 16 Pro}"
source_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

for required_tool in "$qt_cmake" "$qtpaths" "$cmake_bin" "$xcodebuild_bin"; do
    if ! command -v "$required_tool" >/dev/null 2>&1; then
        echo "Required tool is unavailable: $required_tool" >&2
        exit 2
    fi
done

for build_dir in "$DELEARNER_IOS_SIM_BUILD" "$DELEARNER_IOS_DEVICE_BUILD"; do
    if [[ -e "$build_dir" ]]; then
        echo "iOS build directories must not exist for the clean gate: $build_dir" >&2
        exit 2
    fi
done

if [[ "$($qtpaths --qt-version)" != "6.8.3" ]]; then
    echo "The official Qt iOS kit must be version 6.8.3." >&2
    exit 2
fi
if [[ "$($xcodebuild_bin -version | head -n 1)" != "Xcode 16.3" ]]; then
    echo "Xcode 16.3 is required by the frozen iOS baseline." >&2
    exit 2
fi

"$qt_cmake" \
    -S "$source_dir" \
    -B "$DELEARNER_IOS_SIM_BUILD" \
    -G Xcode \
    -DCMAKE_OSX_SYSROOT=iphonesimulator \
    -DCMAKE_OSX_DEPLOYMENT_TARGET=16.0 \
    -DQT_HOST_PATH="$DELEARNER_QT_ROOT/6.8.3/macos" \
    -DDELEARNER_BUILD_APP=ON \
    -DDELEARNER_BUILD_TESTS=OFF

"$xcodebuild_bin" \
    -project "$DELEARNER_IOS_SIM_BUILD/delearner.xcodeproj" \
    -scheme delearner \
    -configuration Debug \
    -destination "platform=iOS Simulator,name=$simulator_name" \
    CODE_SIGNING_ALLOWED=NO \
    build

"$qt_cmake" \
    -S "$source_dir" \
    -B "$DELEARNER_IOS_DEVICE_BUILD" \
    -G Xcode \
    -DCMAKE_OSX_SYSROOT=iphoneos \
    -DCMAKE_OSX_DEPLOYMENT_TARGET=16.0 \
    -DQT_HOST_PATH="$DELEARNER_QT_ROOT/6.8.3/macos" \
    -DDELEARNER_BUILD_APP=ON \
    -DDELEARNER_BUILD_TESTS=OFF

"$xcodebuild_bin" \
    -project "$DELEARNER_IOS_DEVICE_BUILD/delearner.xcodeproj" \
    -scheme delearner \
    -configuration Debug \
    -destination 'generic/platform=iOS' \
    CODE_SIGNING_ALLOWED=NO \
    build

printf 'Simulator app: %s\nDevice app: %s\n' \
    "$DELEARNER_IOS_SIM_BUILD/Debug-iphonesimulator/delearner.app" \
    "$DELEARNER_IOS_DEVICE_BUILD/Debug-iphoneos/delearner.app"

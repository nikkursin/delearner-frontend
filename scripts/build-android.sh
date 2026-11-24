#!/usr/bin/env bash

set -euo pipefail

: "${DELEARNER_QT_ROOT:?Set DELEARNER_QT_ROOT to the official Qt installation root.}"
: "${DELEARNER_ANDROID_SDK:?Set DELEARNER_ANDROID_SDK to the Android SDK root.}"
: "${DELEARNER_ANDROID_NDK:?Set DELEARNER_ANDROID_NDK to NDK 27.2.12479018.}"
: "${DELEARNER_JDK17:?Set DELEARNER_JDK17 to a JDK 17 home.}"
: "${DELEARNER_ANDROID_OPENSSL_ROOT:?Set DELEARNER_ANDROID_OPENSSL_ROOT to the OpenSSL 3.5.9 package root.}"
: "${DELEARNER_BUILD_DIR:?Set DELEARNER_BUILD_DIR to a new Android build directory.}"

qt_cmake="$DELEARNER_QT_ROOT/6.8.3/android_arm64_v8a/bin/qt-cmake"
androiddeployqt="$DELEARNER_QT_ROOT/6.8.3/macos/bin/androiddeployqt"
ninja_bin="${DELEARNER_NINJA:-ninja}"
cmake_bin="${DELEARNER_CMAKE:-cmake}"

for required_tool in "$qt_cmake" "$androiddeployqt" "$ninja_bin" "$cmake_bin"; do
    if ! command -v "$required_tool" >/dev/null 2>&1; then
        echo "Required tool is unavailable: $required_tool" >&2
        exit 2
    fi
done

if [[ -e "$DELEARNER_BUILD_DIR" ]]; then
    echo "DELEARNER_BUILD_DIR must not exist for the clean Android gate." >&2
    exit 2
fi

cmake_bin="$(command -v "$cmake_bin")"
ninja_bin="$(command -v "$ninja_bin")"

if [[ "$(basename "$DELEARNER_ANDROID_NDK")" != "27.2.12479018" ]]; then
    echo "DELEARNER_ANDROID_NDK must select NDK 27.2.12479018." >&2
    exit 2
fi
if [[ ! -d "$DELEARNER_ANDROID_SDK/platforms/android-35" \
      || ! -d "$DELEARNER_ANDROID_SDK/build-tools/34.0.0" ]]; then
    echo "Android API 35 and Build Tools 34.0.0 are required." >&2
    exit 2
fi
cmake_version="$($cmake_bin --version)"
if [[ "${cmake_version%%$'\n'*}" != "cmake version 3.30.5" \
      || "$($ninja_bin --version)" != "1.12.1" ]]; then
    echo "CMake 3.30.5 and Ninja 1.12.1 are required." >&2
    exit 2
fi
java_version="$("$DELEARNER_JDK17/bin/java" -version 2>&1)"
if [[ ! "$java_version" =~ version\ \"17\. ]]; then
    echo "DELEARNER_JDK17 must select a JDK 17 home." >&2
    exit 2
fi

# Qt 6.8 rejects SDK platform directories with preview/extension suffixes.
# Keep the installed SDK untouched and expose only the pinned platform/build
# tools through a persistent view inside this clean build directory.
sdk_view="$DELEARNER_BUILD_DIR/.android-sdk"
mkdir -p "$sdk_view/platforms" "$sdk_view/build-tools"
for sdk_entry in "$DELEARNER_ANDROID_SDK"/*; do
    sdk_name="$(basename "$sdk_entry")"
    if [[ "$sdk_name" != "platforms" && "$sdk_name" != "build-tools" ]]; then
        ln -s "$sdk_entry" "$sdk_view/$sdk_name"
    fi
done
ln -s "$DELEARNER_ANDROID_SDK/platforms/android-35" \
    "$sdk_view/platforms/android-35"
ln -s "$DELEARNER_ANDROID_SDK/build-tools/34.0.0" \
    "$sdk_view/build-tools/34.0.0"

export ANDROID_SDK_ROOT="$sdk_view"
export ANDROID_NDK_ROOT="$DELEARNER_ANDROID_NDK"
export JAVA_HOME="$DELEARNER_JDK17"
export PATH="$(dirname "$cmake_bin"):$(dirname "$ninja_bin"):$JAVA_HOME/bin:$PATH"

"$qt_cmake" \
    -S "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)" \
    -B "$DELEARNER_BUILD_DIR" \
    -G Ninja \
    -DCMAKE_MAKE_PROGRAM="$ninja_bin" \
    -DQT_HOST_PATH="$DELEARNER_QT_ROOT/6.8.3/macos" \
    -DANDROID_SDK_ROOT="$sdk_view" \
    -DANDROID_NDK="$DELEARNER_ANDROID_NDK" \
    -DANDROID_ABI=arm64-v8a \
    -DANDROID_PLATFORM=android-28 \
    -DDELEARNER_ANDROID_OPENSSL_ROOT="$DELEARNER_ANDROID_OPENSSL_ROOT" \
    -DDELEARNER_BUILD_APP=ON \
    -DDELEARNER_BUILD_TESTS=OFF

"$cmake_bin" --build "$DELEARNER_BUILD_DIR" --target delearner --parallel
"$cmake_bin" --build "$DELEARNER_BUILD_DIR" \
    --target delearner_prepare_apk_dir --parallel

"$androiddeployqt" \
    --input "$DELEARNER_BUILD_DIR/android-delearner-deployment-settings.json" \
    --output "$DELEARNER_BUILD_DIR/android-build" \
    --android-platform android-35 \
    --jdk "$DELEARNER_JDK17" \
    --gradle

"$androiddeployqt" \
    --input "$DELEARNER_BUILD_DIR/android-delearner-deployment-settings.json" \
    --output "$DELEARNER_BUILD_DIR/android-build" \
    --android-platform android-35 \
    --jdk "$DELEARNER_JDK17" \
    --gradle \
    --aab

printf 'APK: %s\nAAB: %s\n' \
    "$DELEARNER_BUILD_DIR/android-build/build/outputs/apk/debug/android-build-debug.apk" \
    "$DELEARNER_BUILD_DIR/android-build/build/outputs/bundle/debug/android-build-debug.aab"

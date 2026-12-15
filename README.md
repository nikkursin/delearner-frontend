# DELearner frontend

DELearner is a plain Qt 6 C++/QML application. The supported build path uses
the official Qt Community Edition and standard Qt deployment tools.

## API origin for desktop and mobile

Before configuring a release build, set the CMake cache entry
`DELEARNER_APPROVED_API_ORIGIN` to the operator-approved HTTPS origin. A fresh
build directory also reads the environment variable of the same name. To
change an existing build, pass `-DDELEARNER_APPROVED_API_ORIGIN=https://HOST`
at configure time, substituting the approved host and optional port.
Every non-Debug application configuration requires this setting.

For local desktop development, configure Debug and explicitly set
`DELEARNER_API_BASE_URL=http://127.0.0.1:8080` when launching the app.
A physical device's loopback refers to the device itself. Use the approved
HTTPS staging hostname for device testing. Release clients reject a runtime
override that differs from the compiled HTTPS origin.

## Session credentials and backups

A saved profile keeps the account and device identifiers needed for offline use
in its authentication JSON. On first read of a legacy profile, the client stores
the bearer using the platform vault before atomically replacing the JSON. If the
vault is locked or the write fails, migration can retry on the next read. The
existing owner can keep working offline. Sign-out preserves local work until it
has a definitive server response and an empty outbox.

On macOS and iOS, Security.framework protects the per-profile private key in
Keychain. The encrypted bearer lives in a backup-excluded Application Support
directory. The iOS private key is device-bound and available when unlocked.
Android uses a non-exportable Android Keystore AES key and an authenticated
ciphertext in the app's no-backup directory. Android app backup is disabled.
Restoring account metadata alone requires signing in again to sync. Backups
made by older app versions may still contain their legacy session file.

## Pinned toolchain

Use these versions for reproducible builds:

- Official Qt Community Edition 6.8.3 with the `macos` host kit and the
  `android_arm64_v8a` and `ios` kits for mobile.
- CMake 3.30.5, Ninja 1.12.1, and ripgrep for the dependency audit.
- macOS uses Xcode 16.3 with Apple Clang 17 and targets macOS 12 or newer.
- Android uses SDK Platform 35, Build Tools 34.0.0, Platform-Tools for
  `adb`, NDK 27.2.12479018 (r27c), JDK 17 (verified with Temurin 17.0.21.1),
  Gradle 8.10, Android Gradle Plugin 8.6.0, and OpenSSL 3.5.9 arm64. The package
  supports Android 9 (API 28) and newer.
- iOS uses Xcode 16.3 with iOS SDK 18.4 and targets iOS 16.0 or newer.

The distributed application uses Qt under LGPLv3. Release artifacts must
include the required Qt/LGPL notice and license, third-party notices, exact
corresponding Qt source, and platform-appropriate relinking materials. A human
licensing/compliance review is required before distributing the statically
linked iOS build.

Run the commands from this frontend repository unless a step says to change
directories. Give each target its own build directory. The packaging scripts
require new build directories.

```sh
export DELEARNER_QT_ROOT=/path/to/Qt
export PATH=/path/to/cmake-3.30.5/bin:/path/to/ninja-1.12.1/bin:$PATH
cmake --version
ninja --version
"$DELEARNER_QT_ROOT/6.8.3/macos/bin/qt-cmake" --version
```

The kit's `qt-cmake` may use the CMake path embedded in its wrapper before
looking on `PATH`. Check that each kit's `qt-cmake --version` reports 3.30.5
before configuring.

## Desktop macOS

Configure, build, test, and run the desktop application.

```sh
export DELEARNER_BUILD_DIR="$PWD/build/plain-qt-6.8.3-macos"

"$DELEARNER_QT_ROOT/6.8.3/macos/bin/qt-cmake" \
  -S . -B "$DELEARNER_BUILD_DIR" -G Ninja \
  -DCMAKE_MAKE_PROGRAM="$(command -v ninja)" \
  -DDELEARNER_BUILD_APP=ON -DDELEARNER_BUILD_TESTS=ON
cmake --build "$DELEARNER_BUILD_DIR" --parallel
ctest --test-dir "$DELEARNER_BUILD_DIR" --output-on-failure
"$DELEARNER_BUILD_DIR/delearner.app/Contents/MacOS/delearner"
```

For Qt Creator, open `CMakeLists.txt`, select the official Desktop Qt 6.8.3
kit, and keep `DELEARNER_BUILD_APP=ON`. Use the matching build directory for
Qt Quick inspection and QML/C++ breakpoints.

## Android arm64

The build script uses official `androiddeployqt` and the Qt Gradle wrapper to
produce a debug APK and AAB. Set the SDK, JDK, and OpenSSL paths first.

```sh
export DELEARNER_ANDROID_SDK=/path/to/android-sdk
export DELEARNER_ANDROID_NDK="$DELEARNER_ANDROID_SDK/ndk/27.2.12479018"
export DELEARNER_JDK17=/path/to/jdk-17
export DELEARNER_ANDROID_OPENSSL_ROOT="$PWD/build/openssl-3.5.9-arm64"
export DELEARNER_BUILD_DIR="$PWD/build/plain-qt-6.8.3-android-arm64"
```

To prepare the OpenSSL libraries, start from a fresh 3.5.9 source archive.
The recipe uses Perl, Make, the pinned NDK, and Patchelf 0.19.3 for the
Android shared-library names.
[OpenSSL Android build notes](https://github.com/openssl/openssl/blob/openssl-3.5.9/NOTES-ANDROID.md) ·
[Qt Android OpenSSL packaging](https://doc.qt.io/qt-6.8/android-openssl-support.html)

```sh
(
  set -e
  cd /path/to/openssl-3.5.9
  export ANDROID_NDK_ROOT="$DELEARNER_ANDROID_NDK"
  export PATH="$ANDROID_NDK_ROOT/toolchains/llvm/prebuilt/darwin-x86_64/bin:$PATH"
  ./Configure android-arm64 -D__ANDROID_API__=28 shared no-tests
  make -j4 build_libs
  openssl_lib_dir="$DELEARNER_ANDROID_OPENSSL_ROOT/arm64-v8a"
  mkdir -p "$openssl_lib_dir"
  cp libcrypto.so "$openssl_lib_dir/libcrypto_3.so"
  cp libssl.so "$openssl_lib_dir/libssl_3.so"
  patchelf --set-soname libcrypto_3.so "$openssl_lib_dir/libcrypto_3.so"
  patchelf --set-soname libssl_3.so --replace-needed libcrypto.so libcrypto_3.so \
    "$openssl_lib_dir/libssl_3.so"
)
```

From the frontend repository, run the build script.

```sh
./scripts/build-android.sh
```

The script writes these artifacts.

- `<build>/android-build/build/outputs/apk/debug/android-build-debug.apk`
- `<build>/android-build/build/outputs/bundle/debug/android-build-debug.aab`

Install and launch on an arm64 device or emulator.

```sh
export PATH="$DELEARNER_ANDROID_SDK/platform-tools:$PATH"
adb install -r "$DELEARNER_BUILD_DIR/android-build/build/outputs/apk/debug/android-build-debug.apk"
adb shell am force-stop com.delearner.app
adb shell monkey -p com.delearner.app -c android.intent.category.LAUNCHER 1
```

In Android Studio, use **Profile or Debug APK** on the debug APK. Map source
paths to this checkout and load symbols from the unstripped
`libdelearner_arm64-v8a.so` under the CMake build directory for LLDB. Rerun
`build-android.sh` in a new build directory after changing C++ or QML.

## iOS simulator and device

Install the iOS 18.4 simulator runtime in Xcode and create an iPhone 16 Pro
simulator. The script generates Xcode projects and builds the `delearner`
scheme for the simulator and an unsigned device target.

```sh
export DELEARNER_IOS_SIM_BUILD="$PWD/build/plain-qt-6.8.3-ios-simulator"
export DELEARNER_IOS_DEVICE_BUILD="$PWD/build/plain-qt-6.8.3-ios-device"

./scripts/build-ios.sh
```

To generate and build the simulator project directly, use the Xcode generator.

```sh
"$DELEARNER_QT_ROOT/6.8.3/ios/bin/qt-cmake" \
  -S . -B "$DELEARNER_IOS_SIM_BUILD" -G Xcode \
  -DCMAKE_OSX_SYSROOT=iphonesimulator \
  -DCMAKE_OSX_DEPLOYMENT_TARGET=16.0 \
  -DQT_HOST_PATH="$DELEARNER_QT_ROOT/6.8.3/macos" \
  -DDELEARNER_BUILD_APP=ON -DDELEARNER_BUILD_TESTS=OFF
xcodebuild -list -project "$DELEARNER_IOS_SIM_BUILD/delearner.xcodeproj"
xcodebuild -project "$DELEARNER_IOS_SIM_BUILD/delearner.xcodeproj" \
  -scheme delearner -configuration Debug \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro' \
  CODE_SIGNING_ALLOWED=NO build
```

CMake generates `<build>/delearner.xcodeproj` in each build directory. Open the
project that matches the intended destination.

1. Run the configure above, then open
   `<build>/delearner.xcodeproj` (for example,
   `open "$DELEARNER_IOS_SIM_BUILD/delearner.xcodeproj"`).
2. Select the `delearner` scheme and the iPhone 16 Pro simulator, then click
   Run. For an `x86_64` simulator build on Apple Silicon, use a universal
   iOS 18.4 runtime and select the Rosetta destination under **Product >
   Destination > Destination Architectures**.
   [Xcode destination settings](https://developer.apple.com/documentation/technotes/tn3117-resolving-build-errors-for-apple-silicon)
3. For a physical device, use the script's device project or repeat the
   configure command with `-B "$DELEARNER_IOS_DEVICE_BUILD"` and
   `-DCMAKE_OSX_SYSROOT=iphoneos`. Open that project and select the
   `delearner` target. Under **Signing & Capabilities**, enable automatic
   signing and choose the team that owns `com.delearner.app`. Connect and
   select the device, select the `delearner` scheme, and click Run.

## Dependency audit and troubleshooting

Run the active dependency audit directly or through CTest.

```sh
./scripts/audit-active-dependencies.sh
ctest --test-dir build/plain-qt-6.8.3-macos -R TestActiveDependencyAudit \
  --output-on-failure
```

If CMake cannot find Qt, confirm that `DELEARNER_QT_ROOT` points to the parent
of `6.8.3` and that the selected kit directory exists. Do not reuse one build
directory across desktop, Android, simulator, and device kits. Use a physical
build path, such as `/private/tmp` on macOS, to avoid Qt MOC include errors
through a symlinked path. For Android, verify SDK licenses and the pinned
packages before packaging. For iOS, check
`xcodebuild -version` and `xcodebuild -showsdks` if the generator or simulator
destination is unavailable. Reconfigure in a new build directory when switching
toolchains.

foreach(required_file ROOT_CMAKE ANDROID_MANIFEST ANDROID_GRADLE ANDROID_ACTIVITY
                      ANDROID_BUILD_SCRIPT)
    if(NOT EXISTS "${${required_file}}")
        message(FATAL_ERROR "Required Android packaging file is missing: ${${required_file}}")
    endif()
endforeach()

file(READ "${ROOT_CMAKE}" root_cmake)
file(READ "${ANDROID_MANIFEST}" android_manifest)
file(READ "${ANDROID_GRADLE}" android_gradle)
file(READ "${ANDROID_ACTIVITY}" android_activity)
file(READ "${ANDROID_BUILD_SCRIPT}" android_build_script)

foreach(required_cmake
        [[set(PRODUCT_IDENTIFIER "com.delearner.app")]]
        [[QT_ANDROID_PACKAGE_NAME "${PRODUCT_IDENTIFIER}"]]
        [[QT_ANDROID_VERSION_CODE "${PRODUCT_VERSION_CODE}"]]
        [[QT_ANDROID_VERSION_NAME "${PRODUCT_VERSION_NAME}"]]
        [[QT_ANDROID_MIN_SDK_VERSION 28]]
        [[QT_ANDROID_TARGET_SDK_VERSION 35]]
        [[QT_ANDROID_EXTRA_LIBS "${DELEARNER_ANDROID_OPENSSL_LIBS}"]])
    string(FIND "${root_cmake}" "${required_cmake}" position)
    if(position EQUAL -1)
        message(FATAL_ERROR "Android CMake metadata is missing: ${required_cmake}")
    endif()
endforeach()

foreach(required_manifest
        [[org.qtproject.qt.android.bindings.QtApplication]]
        [[com.delearner.app.DLQtActivity]]
        [[android:screenOrientation="unspecified"]]
        [[android.permission.INTERNET]]
        [[android.permission.ACCESS_NETWORK_STATE]]
        [[${applicationId}.fileprovider]])
    string(FIND "${android_manifest}" "${required_manifest}" position)
    if(position EQUAL -1)
        message(FATAL_ERROR "Android manifest is missing: ${required_manifest}")
    endif()
endforeach()

foreach(required_gradle
        [[com.android.tools.build:gradle:8.6.0]]
        [[apply plugin: qtGradlePluginType]]
        [[qtAndroidDir + '/src']]
        [[applicationId androidPackageName]]
        [[targetSdkVersion qtTargetSdkVersion]])
    string(FIND "${android_gradle}" "${required_gradle}" position)
    if(position EQUAL -1)
        message(FATAL_ERROR "Android Gradle configuration is missing: ${required_gradle}")
    endif()
endforeach()

foreach(required_activity
        [[extends QtActivity]]
        [[setOnApplyWindowInsetsListener]]
        [[getDisplayCutout()]]
        [[onConfigurationChanged]]
        [[onResume()]]
        [[requestApplyInsets()]])
    string(FIND "${android_activity}" "${required_activity}" position)
    if(position EQUAL -1)
        message(FATAL_ERROR "Android safe-area activity is missing: ${required_activity}")
    endif()
endforeach()

foreach(required_script
        [[android_arm64_v8a/bin/qt-cmake]]
        [[android-delearner-deployment-settings.json]]
        [[--android-platform android-35]]
        [[--gradle]])
    string(FIND "${android_build_script}" "${required_script}" position)
    if(position EQUAL -1)
        message(FATAL_ERROR "Android build script is missing: ${required_script}")
    endif()
endforeach()

string(TOLOWER
       "${root_cmake}${android_manifest}${android_gradle}${android_activity}${android_build_script}"
       android_sources_lower)
foreach(forbidden
        "felgo"
        "admob"
        "com.google.android.gms.ads"
        "android.permission.camera"
        "android.permission.record_audio"
        "android.permission.write_external_storage"
        "android.permission.access_fine_location"
        "android.permission.bluetooth")
    string(FIND "${android_sources_lower}" "${forbidden}" position)
    if(NOT position EQUAL -1)
        message(FATAL_ERROR "Android packaging retains forbidden dependency/permission: ${forbidden}")
    endif()
endforeach()

message(STATUS "Official-Qt Android packaging checks passed")

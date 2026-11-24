foreach(required_file ROOT_CMAKE IOS_INFO_PLIST IOS_SAFE_AREA IOS_SHARE_SERVICE
                      IOS_BUILD_SCRIPT APP_ICON_CONTENTS IOS_LAUNCH_SCREEN)
    if(NOT EXISTS "${${required_file}}")
        message(FATAL_ERROR "Required iOS packaging file is missing: ${${required_file}}")
    endif()
endforeach()

file(READ "${ROOT_CMAKE}" root_cmake)
file(READ "${IOS_INFO_PLIST}" ios_info_plist)
file(READ "${IOS_SAFE_AREA}" ios_safe_area)
file(READ "${IOS_SHARE_SERVICE}" ios_share_service)
file(READ "${IOS_BUILD_SCRIPT}" ios_build_script)
file(READ "${APP_ICON_CONTENTS}" app_icon_contents)

foreach(required_cmake
        [[set(PRODUCT_IDENTIFIER "com.delearner.app")]]
        [[MACOSX_BUNDLE_GUI_IDENTIFIER "${PRODUCT_IDENTIFIER}"]]
        [[MACOSX_BUNDLE_INFO_PLIST]]
        [[MACOSX_BUNDLE_SHORT_VERSION_STRING "${PRODUCT_VERSION_NAME}"]]
        [[MACOSX_BUNDLE_BUNDLE_VERSION "${PRODUCT_VERSION_CODE}"]]
        [[QT_IOS_LAUNCH_SCREEN]]
        [[XCODE_ATTRIBUTE_PRODUCT_BUNDLE_IDENTIFIER "${PRODUCT_IDENTIFIER}"]]
        [[XCODE_ATTRIBUTE_ASSETCATALOG_COMPILER_APPICON_NAME "AppIcon"]]
        [[src/Platform/DLSafeArea_ios.mm]]
        [[src/Services/DLDatabaseExportService_ios.mm]])
    string(FIND "${root_cmake}" "${required_cmake}" position)
    if("${position}" STREQUAL "-1")
        message(FATAL_ERROR "iOS CMake packaging is missing: ${required_cmake}")
    endif()
endforeach()

foreach(required_plist
        [[<string>DELerner</string>]]
        [[<string>$(PRODUCT_BUNDLE_IDENTIFIER)</string>]]
        [[<string>$(MARKETING_VERSION)</string>]]
        [[<string>$(CURRENT_PROJECT_VERSION)</string>]]
        [[<string>Launch Screen</string>]]
        [[UIInterfaceOrientationPortrait]]
        [[UIInterfaceOrientationLandscapeLeft]]
        [[UIInterfaceOrientationLandscapeRight]])
    string(FIND "${ios_info_plist}" "${required_plist}" position)
    if("${position}" STREQUAL "-1")
        message(FATAL_ERROR "iOS plist is missing: ${required_plist}")
    endif()
endforeach()

foreach(forbidden_plist
        "GADApplicationIdentifier"
        "NSAppTransportSecurity"
        "NSAllowsArbitraryLoads"
        "NSCameraUsageDescription"
        "NSPhotoLibraryUsageDescription"
        "NSBluetoothAlwaysUsageDescription"
        "NSMicrophoneUsageDescription"
        "NSLocationWhenInUseUsageDescription"
        "NSContactsUsageDescription")
    string(FIND "${ios_info_plist}" "${forbidden_plist}" position)
    if(NOT "${position}" STREQUAL "-1")
        message(FATAL_ERROR "Unused iOS capability/advertising metadata remains: ${forbidden_plist}")
    endif()
endforeach()

foreach(required_safe_area
        "window.safeAreaInsets"
        "UIApplicationDidBecomeActiveNotification"
        "UIWindowDidBecomeKeyNotification"
        "UIDeviceOrientationDidChangeNotification"
        "safeArea->setInsets(insets.top")
    string(FIND "${ios_safe_area}" "${required_safe_area}" position)
    if("${position}" STREQUAL "-1")
        message(FATAL_ERROR "iOS safe-area adapter is missing: ${required_safe_area}")
    endif()
endforeach()

foreach(required_share_service
        "UIActivityViewController"
        "UIPopoverPresentationController"
        "UIApplication.sharedApplication.connectedScenes")
    string(FIND "${ios_share_service}" "${required_share_service}" position)
    if("${position}" STREQUAL "-1")
        message(FATAL_ERROR "iOS database sharing is missing: ${required_share_service}")
    endif()
endforeach()

foreach(required_build_step
        [[6.8.3/ios/bin/qt-cmake]]
        [[-DCMAKE_OSX_SYSROOT=iphonesimulator]]
        [[-DCMAKE_OSX_SYSROOT=iphoneos]]
        [[-DCMAKE_OSX_DEPLOYMENT_TARGET=16.0]]
        [[platform=iOS Simulator]]
        [[generic/platform=iOS]]
        [[CODE_SIGNING_ALLOWED=NO]])
    string(FIND "${ios_build_script}" "${required_build_step}" position)
    if("${position}" STREQUAL "-1")
        message(FATAL_ERROR "Repeatable iOS build is missing: ${required_build_step}")
    endif()
endforeach()

foreach(forbidden_build_reference "Felgo" "AdMob" "GoogleMobileAds")
    string(FIND "${root_cmake}${ios_info_plist}${ios_build_script}"
           "${forbidden_build_reference}" position)
    if(NOT "${position}" STREQUAL "-1")
        message(FATAL_ERROR "Active iOS packaging still references: ${forbidden_build_reference}")
    endif()
endforeach()

string(FIND "${app_icon_contents}" [["idiom" : "ios-marketing"]] marketing_icon)
if("${marketing_icon}" STREQUAL "-1")
    message(FATAL_ERROR "The iOS AppIcon catalog lacks its marketing icon")
endif()

message(STATUS "Official-Qt iOS packaging checks passed")

cmake_minimum_required(VERSION 3.16)

project(delearner VERSION 1.0.0 LANGUAGES CXX)

set(CMAKE_AUTOMOC ON)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

if(IOS)
    enable_language(OBJCXX)
endif()

# Project identifier and version. Platform packaging tasks make these values
# authoritative for Android and iOS.
set(PRODUCT_IDENTIFIER "com.delearner.app")
set(PRODUCT_VERSION_NAME "1.0.0")
set(PRODUCT_VERSION_CODE 1)

# Find all QML/JS files for the QML compiler:
file(GLOB_RECURSE QmlFiles CONFIGURE_DEPENDS RELATIVE ${CMAKE_CURRENT_SOURCE_DIR} qml/*.qml qml/*.js)

# Find all non-QML/JS files in the qml and assets folder to add as resources:
file(GLOB_RECURSE AssetsFiles CONFIGURE_DEPENDS RELATIVE ${CMAKE_CURRENT_SOURCE_DIR} assets/* qml/*)
list(REMOVE_ITEM AssetsFiles ${QmlFiles})
list(REMOVE_DUPLICATES AssetsFiles)

find_package(Qt6 REQUIRED COMPONENTS
    Core
    Gui
    Network
    Qml
    Quick
    QuickControls2
    Sql
    Svg
)
qt_standard_project_setup(REQUIRES 6.8)

set(DELEARNER_BUILD_TESTS_DEFAULT ON)
if(IOS)
    set(DELEARNER_BUILD_TESTS_DEFAULT OFF)
endif()
option(DELEARNER_BUILD_TESTS "Build the frontend test suite." ${DELEARNER_BUILD_TESTS_DEFAULT})
if(DELEARNER_BUILD_TESTS)
    find_package(Qt6 REQUIRED COMPONENTS Test)
endif()

option(DELEARNER_BUILD_APP "Build the plain-Qt application target." ON)

set(DELEARNER_CORE_SOURCES
    src/Auth/DLApiOrigin.cpp
    src/Auth/DLAuthSession.cpp
    src/Auth/DLAuthSession.h
    src/Auth/DLAuthSessionStore.cpp
    src/Auth/DLAuthSessionStore.h
    src/Auth/DLClientAuthService.cpp
    src/Auth/DLClientAuthService.h
    src/Auth/DLRegistrationValidator.cpp
    src/Auth/DLRegistrationValidator.h
    src/Logging/DLLogging.cpp
    src/Logging/DLLogging.h
    src/Managers/DLDatabaseManager.cpp
    src/Managers/DLDatabaseManager.h
    src/Repositories/DLGroupRepository.cpp
    src/Repositories/DLGroupRepository.h
    src/Repositories/DLLearningDayRepository.cpp
    src/Repositories/DLLearningDayRepository.h
    src/Repositories/DLAppSettingRepository.cpp
    src/Repositories/DLAppSettingRepository.h
    src/Repositories/DLQuizRepository.cpp
    src/Repositories/DLQuizRepository.h
    src/Repositories/DLReviewStatsRepository.cpp
    src/Repositories/DLReviewStatsRepository.h
    src/Repositories/DLWordRepository.cpp
    src/Repositories/DLWordRepository.h
    src/Services/DLDatabaseMaintenanceService.cpp
    src/Services/DLDatabaseMaintenanceService.h
    src/Services/DLGroupService.cpp
    src/Services/DLGroupService.h
    src/Services/DLQuizService.cpp
    src/Services/DLQuizService.h
    src/Services/DLQuizSession.cpp
    src/Services/DLQuizSession.h
    src/Services/DLWordService.cpp
    src/Services/DLWordService.h
    src/Sync/DLDeviceIdentityStore.cpp
    src/Sync/DLDeviceIdentityStore.h
    src/Sync/DLBootstrapStateRestorer.cpp
    src/Sync/DLBootstrapStateRestorer.h
    src/Sync/DLRemoteChangeReconciler.cpp
    src/Sync/DLRemoteChangeReconciler.h
    src/Sync/DLSyncCoordinator.cpp
    src/Sync/DLSyncCoordinator.h
    src/Sync/DLSyncRequestBuilder.cpp
    src/Sync/DLSyncRequestBuilder.h
    src/Sync/DLSyncEventSerializer.cpp
    src/Sync/DLSyncEventSerializer.h
    src/Models/DLModelMappers.cpp
    src/Models/DLModelMappers.h
    src/Models/DLQuizQuestion.h
    src/Models/DLQuizResult.h
    src/Models/DLWord.h
    src/Models/DLWordForms.h
    src/Models/DLWordGroup.h
    src/Models/DLWordReviewStats.h
)

qt_add_library(delearner_core STATIC
    ${DELEARNER_CORE_SOURCES}
)

if(APPLE)
    enable_language(OBJCXX)
    target_sources(delearner_core PRIVATE src/Auth/DLCredentialVaultApple.mm)
    set_source_files_properties(src/Auth/DLCredentialVaultApple.mm PROPERTIES COMPILE_OPTIONS "-fobjc-arc")
    target_link_libraries(delearner_core PRIVATE "-framework Security" "-framework Foundation")
elseif(ANDROID)
    target_sources(delearner_core PRIVATE src/Auth/DLCredentialVaultAndroid.cpp)
else()
    target_sources(delearner_core PRIVATE src/Auth/DLCredentialVaultUnavailable.cpp)
endif()

target_include_directories(delearner_core
    PUBLIC
        ${CMAKE_CURRENT_SOURCE_DIR}/src
        ${CMAKE_CURRENT_SOURCE_DIR}/src/Auth
        ${CMAKE_CURRENT_SOURCE_DIR}/src/Logging
        ${CMAKE_CURRENT_SOURCE_DIR}/src/Managers
        ${CMAKE_CURRENT_SOURCE_DIR}/src/Models
        ${CMAKE_CURRENT_SOURCE_DIR}/src/Repositories
        ${CMAKE_CURRENT_SOURCE_DIR}/src/Services
        ${CMAKE_CURRENT_SOURCE_DIR}/src/Sync
)
set(DELEARNER_APPROVED_API_ORIGIN "$ENV{DELEARNER_APPROVED_API_ORIGIN}" CACHE STRING
    "Approved release API origin (https://hostname with optional port)")
if(NOT "${DELEARNER_APPROVED_API_ORIGIN}" STREQUAL "")
    if(NOT DELEARNER_APPROVED_API_ORIGIN MATCHES
            "^https://[a-zA-Z0-9-]+([.][a-zA-Z0-9-]+)*(:([0-9]+))?/?$")
        message(FATAL_ERROR "DELEARNER_APPROVED_API_ORIGIN must be an HTTPS origin")
    elseif(CMAKE_MATCH_3 AND CMAKE_MATCH_3 GREATER 65535)
        message(FATAL_ERROR "DELEARNER_APPROVED_API_ORIGIN port is out of range")
    endif()
elseif(DELEARNER_BUILD_APP AND NOT CMAKE_CONFIGURATION_TYPES AND NOT CMAKE_BUILD_TYPE STREQUAL "Debug")
    message(FATAL_ERROR "Set DELEARNER_APPROVED_API_ORIGIN to build a non-Debug application")
endif()
target_compile_definitions(delearner_core PRIVATE
    DELEARNER_APPROVED_API_ORIGIN="${DELEARNER_APPROVED_API_ORIGIN}"
    $<$<CONFIG:Debug>:DELEARNER_DEBUG_ORIGIN>)
target_link_libraries(delearner_core PUBLIC Qt6::Core Qt6::Network Qt6::Sql)

if(DELEARNER_BUILD_APP)
    qt_add_executable(delearner
        main.cpp
        src/Managers/DLAppStateManager.cpp
        src/Managers/DLAppStateManager.h
        src/Platform/DLSafeArea.cpp
        src/Platform/DLSafeArea.h
        src/Services/DLDatabaseExportService.cpp
        src/Services/DLDatabaseExportService.h
    )

    if(NOT DELEARNER_APPROVED_API_ORIGIN)
        target_compile_definitions(delearner PRIVATE
            $<$<NOT:$<CONFIG:Debug>>:DELEARNER_MISSING_RELEASE_ORIGIN>)
    endif()

    if(IOS)
        target_sources(delearner PRIVATE
            src/Platform/DLSafeArea_ios.mm
            src/Services/DLDatabaseExportService_ios.mm
            "${CMAKE_CURRENT_SOURCE_DIR}/ios/Assets.xcassets"
        )
        set_source_files_properties(
            "${CMAKE_CURRENT_SOURCE_DIR}/ios/Assets.xcassets"
            PROPERTIES MACOSX_PACKAGE_LOCATION Resources
        )
    endif()

    if(ANDROID)
        set(DELEARNER_ANDROID_OPENSSL_ROOT "" CACHE PATH
            "Directory containing arm64-v8a/libcrypto_3.so and libssl_3.so")
        set(DELEARNER_ANDROID_OPENSSL_LIB_DIR
            "${DELEARNER_ANDROID_OPENSSL_ROOT}/arm64-v8a")
        set(DELEARNER_ANDROID_OPENSSL_LIBS
            "${DELEARNER_ANDROID_OPENSSL_LIB_DIR}/libcrypto_3.so"
            "${DELEARNER_ANDROID_OPENSSL_LIB_DIR}/libssl_3.so")
        foreach(openssl_lib IN LISTS DELEARNER_ANDROID_OPENSSL_LIBS)
            if(NOT EXISTS "${openssl_lib}")
                message(FATAL_ERROR
                    "Android requires the pinned OpenSSL libraries; missing ${openssl_lib}")
            endif()
        endforeach()

        set_property(TARGET delearner PROPERTY QT_ANDROID_PACKAGE_SOURCE_DIR
            "${CMAKE_CURRENT_SOURCE_DIR}/android")
        set_target_properties(delearner PROPERTIES
            QT_ANDROID_PACKAGE_NAME "${PRODUCT_IDENTIFIER}"
            QT_ANDROID_VERSION_CODE "${PRODUCT_VERSION_CODE}"
            QT_ANDROID_VERSION_NAME "${PRODUCT_VERSION_NAME}"
            QT_ANDROID_MIN_SDK_VERSION 28
            QT_ANDROID_TARGET_SDK_VERSION 35
            QT_ANDROID_EXTRA_LIBS "${DELEARNER_ANDROID_OPENSSL_LIBS}"
        )
    endif()

    qt_add_qml_module(delearner
        URI delearner
        VERSION 1.0
        OUTPUT_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/qml/delearner"
        QML_FILES ${QmlFiles}
        RESOURCES ${AssetsFiles}
    )

    target_compile_definitions(delearner
        PRIVATE
            $<$<OR:$<CONFIG:Debug>,$<CONFIG:RelWithDebInfo>>:QT_QML_DEBUG>)

    target_link_libraries(delearner PRIVATE
        delearner_core
        Qt6::Core
        Qt6::Gui
        Qt6::Network
        Qt6::Qml
        Qt6::Quick
        Qt6::QuickControls2
        Qt6::Sql
        Qt6::Svg
    )

    if(APPLE)
        set_target_properties(delearner PROPERTIES
            MACOSX_BUNDLE TRUE
            MACOSX_BUNDLE_BUNDLE_NAME "DELerner"
            MACOSX_BUNDLE_EXECUTABLE_NAME delearner
        )
    endif()

    if(IOS)
        target_link_libraries(delearner PRIVATE "-framework UIKit")
        set_target_properties(delearner PROPERTIES
            MACOSX_BUNDLE_GUI_IDENTIFIER "${PRODUCT_IDENTIFIER}"
            MACOSX_BUNDLE_INFO_PLIST
                "${CMAKE_CURRENT_SOURCE_DIR}/ios/Project-Info.plist"
            MACOSX_BUNDLE_SHORT_VERSION_STRING "${PRODUCT_VERSION_NAME}"
            MACOSX_BUNDLE_BUNDLE_VERSION "${PRODUCT_VERSION_CODE}"
            QT_IOS_LAUNCH_SCREEN
                "${CMAKE_CURRENT_SOURCE_DIR}/ios/Launch Screen.storyboard"
            XCODE_ATTRIBUTE_PRODUCT_BUNDLE_IDENTIFIER "${PRODUCT_IDENTIFIER}"
            XCODE_ATTRIBUTE_MARKETING_VERSION "${PRODUCT_VERSION_NAME}"
            XCODE_ATTRIBUTE_CURRENT_PROJECT_VERSION "${PRODUCT_VERSION_CODE}"
            XCODE_ATTRIBUTE_TARGETED_DEVICE_FAMILY "1,2"
            XCODE_ATTRIBUTE_ASSETCATALOG_COMPILER_APPICON_NAME "AppIcon"
        )
    endif()
endif()

if(DELEARNER_BUILD_TESTS)
    enable_testing()
    add_subdirectory(tests)
endif()

set(DELEARNER_TESTS
    TestDatabaseManager
    TestAppSettingRepository
    TestGroupRepository
    TestWordRepository
    TestReviewStatsRepository
    TestLearningDayRepository
    TestQuizRepository
    TestQuizService
    TestSyncEventSerializer
    TestRemoteChangeReconciler
    TestSyncCoordinator
    TestBootstrapStateRestorer
    TestTransactionalOutbox
    TestAuthSessionStore
    TestRegistrationValidator
    TestDeviceIdentityAndSyncContext
)

foreach(test_name IN LISTS DELEARNER_TESTS)
    qt_add_executable(${test_name}
        ${test_name}.cpp
    )

    target_link_libraries(${test_name}
        PRIVATE
            delearner_core
            Qt6::Test
            Qt6::Network
            Qt6::Sql
    )

    add_test(NAME ${test_name} COMMAND ${test_name})
endforeach()

foreach(test_name IN ITEMS TestAuthSessionStore TestDeviceIdentityAndSyncContext TestRegistrationValidator)
    target_sources(${test_name} PRIVATE FakeCredentialVault.cpp)
endforeach()

if(APPLE OR ANDROID)
    qt_add_executable(TestNativeCredentialVault TestNativeCredentialVault.cpp)
    target_link_libraries(TestNativeCredentialVault PRIVATE delearner_core Qt6::Test Qt6::Gui)
    if(ANDROID)
        # Use Qt's test activity. Only the vault Java class belongs in this APK.
        set(vault_java_path src/com/delearner/app/DLCredentialVault.java)
        configure_file("${CMAKE_CURRENT_SOURCE_DIR}/../android/${vault_java_path}"
            "${CMAKE_CURRENT_BINARY_DIR}/vault-package/${vault_java_path}" COPYONLY)
        set_target_properties(TestNativeCredentialVault PROPERTIES
            QT_ANDROID_PACKAGE_SOURCE_DIR "${CMAKE_CURRENT_BINARY_DIR}/vault-package"
            QT_ANDROID_PACKAGE_NAME "com.delearner.vaulttest.nativecheck")
    endif()
    add_test(NAME TestNativeCredentialVault COMMAND TestNativeCredentialVault)
endif()

qt_add_executable(TestAppStateAuthBootstrap
    TestAppStateAuthBootstrap.cpp
    FakeCredentialVault.cpp
    ../src/Managers/DLAppStateManager.cpp
    ../src/Services/DLDatabaseExportService.cpp
    ../src/Services/DLDatabaseExportService.h
)

target_link_libraries(TestAppStateAuthBootstrap
    PRIVATE
        delearner_core
        Qt6::Test
        Qt6::Network
        Qt6::Sql
)

add_test(NAME TestAppStateAuthBootstrap COMMAND TestAppStateAuthBootstrap)

qt_add_executable(TestDLSafeArea
    TestDLSafeArea.cpp
    ../src/Platform/DLSafeArea.cpp
    ../src/Platform/DLSafeArea.h
)
target_include_directories(TestDLSafeArea PRIVATE ../src)
target_link_libraries(TestDLSafeArea PRIVATE Qt6::Core Qt6::Test)
add_test(NAME TestDLSafeArea COMMAND TestDLSafeArea)

add_test(
    NAME TestPlainQtRuntime
    COMMAND "${CMAKE_COMMAND}"
            -DROOT_CMAKE=${CMAKE_CURRENT_SOURCE_DIR}/../CMakeLists.txt
            -DMAIN_CPP=${CMAKE_CURRENT_SOURCE_DIR}/../main.cpp
            -DMAIN_QML=${CMAKE_CURRENT_SOURCE_DIR}/../qml/Main.qml
            -DAPP_PAGE_QML=${CMAKE_CURRENT_SOURCE_DIR}/../qml/Views/DLAppPage.qml
            -P ${CMAKE_CURRENT_SOURCE_DIR}/TestPlainQtRuntime.cmake
)

add_test(
    NAME TestAndroidPackaging
    COMMAND "${CMAKE_COMMAND}"
            -DROOT_CMAKE=${CMAKE_CURRENT_SOURCE_DIR}/../CMakeLists.txt
            -DANDROID_MANIFEST=${CMAKE_CURRENT_SOURCE_DIR}/../android/AndroidManifest.xml
            -DANDROID_GRADLE=${CMAKE_CURRENT_SOURCE_DIR}/../android/build.gradle
            -DANDROID_ACTIVITY=${CMAKE_CURRENT_SOURCE_DIR}/../android/src/com/delearner/app/DLQtActivity.java
            -DANDROID_BUILD_SCRIPT=${CMAKE_CURRENT_SOURCE_DIR}/../scripts/build-android.sh
            -P ${CMAKE_CURRENT_SOURCE_DIR}/TestAndroidPackaging.cmake
)

add_test(
    NAME TestIosPackaging
    COMMAND "${CMAKE_COMMAND}"
            -DROOT_CMAKE=${CMAKE_CURRENT_SOURCE_DIR}/../CMakeLists.txt
            -DIOS_INFO_PLIST=${CMAKE_CURRENT_SOURCE_DIR}/../ios/Project-Info.plist
            -DIOS_SAFE_AREA=${CMAKE_CURRENT_SOURCE_DIR}/../src/Platform/DLSafeArea_ios.mm
            -DIOS_SHARE_SERVICE=${CMAKE_CURRENT_SOURCE_DIR}/../src/Services/DLDatabaseExportService_ios.mm
            -DIOS_BUILD_SCRIPT=${CMAKE_CURRENT_SOURCE_DIR}/../scripts/build-ios.sh
            -DAPP_ICON_CONTENTS=${CMAKE_CURRENT_SOURCE_DIR}/../ios/Assets.xcassets/AppIcon.appiconset/Contents.json
            -DIOS_LAUNCH_SCREEN=${CMAKE_CURRENT_SOURCE_DIR}/../ios/Launch\ Screen.storyboard
            -P ${CMAKE_CURRENT_SOURCE_DIR}/TestIosPackaging.cmake
)

add_test(
    NAME TestActiveDependencyAudit
    COMMAND ${CMAKE_CURRENT_SOURCE_DIR}/test_active_dependency_audit.sh
)

add_test(
    NAME TestProductionSettingsUi
    COMMAND "${CMAKE_COMMAND}"
            -DSETTINGS_QML=${CMAKE_CURRENT_SOURCE_DIR}/../qml/Views/DLSettingsPage.qml
            -DBOTTOM_NAVIGATION_QML=${CMAKE_CURRENT_SOURCE_DIR}/../qml/Components/DLBottomNavigation.qml
            -P ${CMAKE_CURRENT_SOURCE_DIR}/TestProductionSettingsUi.cmake
)

add_test(
    NAME TestResponsiveNavigationUi
    COMMAND "${CMAKE_COMMAND}"
            -DMAIN_QML=${CMAKE_CURRENT_SOURCE_DIR}/../qml/Main.qml
            -DAPP_PAGE_QML=${CMAKE_CURRENT_SOURCE_DIR}/../qml/Views/DLAppPage.qml
            -DBOTTOM_NAVIGATION_QML=${CMAKE_CURRENT_SOURCE_DIR}/../qml/Components/DLBottomNavigation.qml
            -DIOS_INFO_PLIST=${CMAKE_CURRENT_SOURCE_DIR}/../ios/Project-Info.plist
            -P ${CMAKE_CURRENT_SOURCE_DIR}/TestResponsiveNavigationUi.cmake
)

add_test(
    NAME TestArticleQuizSessionUi
    COMMAND "${CMAKE_COMMAND}"
            -DARTICLE_SESSION_QML=${CMAKE_CURRENT_SOURCE_DIR}/../qml/Views/DLArticleQuizSessionPage.qml
            -P ${CMAKE_CURRENT_SOURCE_DIR}/TestArticleQuizSessionUi.cmake
)

add_test(
    NAME TestTranslationQuizSessionUi
    COMMAND "${CMAKE_COMMAND}"
            -DTRANSLATION_SESSION_QML=${CMAKE_CURRENT_SOURCE_DIR}/../qml/Views/DLTranslationQuizSessionPage.qml
            -P ${CMAKE_CURRENT_SOURCE_DIR}/TestTranslationQuizSessionUi.cmake
)

add_test(
    NAME TestQuizSessionLayoutUi
    COMMAND "${CMAKE_COMMAND}"
            -DTRANSLATION_SESSION_QML=${CMAKE_CURRENT_SOURCE_DIR}/../qml/Views/DLTranslationQuizSessionPage.qml
            -DARTICLE_SESSION_QML=${CMAKE_CURRENT_SOURCE_DIR}/../qml/Views/DLArticleQuizSessionPage.qml
            -P ${CMAKE_CURRENT_SOURCE_DIR}/TestQuizSessionLayoutUi.cmake
)

add_test(
    NAME TestQuizResultsUi
    COMMAND "${CMAKE_COMMAND}"
            -DQUIZ_RESULTS_QML=${CMAKE_CURRENT_SOURCE_DIR}/../qml/Views/DLQuizResultsPage.qml
            -P ${CMAKE_CURRENT_SOURCE_DIR}/TestQuizResultsUi.cmake
)

find_program(PYTHON3_EXECUTABLE python3)
get_filename_component(DELEARNER_ROOT_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../.." ABSOLUTE)
if(TARGET TestSyncEventSerializer)
    target_compile_definitions(TestSyncEventSerializer
        PRIVATE
            DELEARNER_ROOT_DIR="${DELEARNER_ROOT_DIR}"
    )
endif()
if(TARGET TestAuthSessionStore)
    target_compile_definitions(TestAuthSessionStore
        PRIVATE
            DELEARNER_ROOT_DIR="${DELEARNER_ROOT_DIR}"
    )
endif()
if(TARGET TestRegistrationValidator)
    target_compile_definitions(TestRegistrationValidator
        PRIVATE
            DELEARNER_ROOT_DIR="${DELEARNER_ROOT_DIR}"
    )
endif()
set(DELEARNER_CONTRACT_VALIDATOR "${DELEARNER_ROOT_DIR}/contracts/validate_contract_fixtures.py")
set(DELEARNER_CONTRACT_FIXTURE_DIR "${DELEARNER_ROOT_DIR}/contracts/fixtures/v1")
set(DELEARNER_V2_WORD_GROUP_FIXTURE_DIR "${DELEARNER_ROOT_DIR}/contracts/fixtures/v2")
set(DELEARNER_V2_1_LEARNING_DAY_FIXTURE_DIR "${DELEARNER_ROOT_DIR}/contracts/fixtures/v2.1")

if(PYTHON3_EXECUTABLE AND EXISTS "${DELEARNER_CONTRACT_VALIDATOR}" AND IS_DIRECTORY "${DELEARNER_CONTRACT_FIXTURE_DIR}")
    add_test(
        NAME TestContractFixtures
        COMMAND "${PYTHON3_EXECUTABLE}" "${DELEARNER_CONTRACT_VALIDATOR}"
                --fixture-dir "${DELEARNER_CONTRACT_FIXTURE_DIR}"
    )
else()
    message(WARNING "Root contract fixture validator is unavailable; TestContractFixtures was not registered.")
endif()

if(PYTHON3_EXECUTABLE AND EXISTS "${DELEARNER_CONTRACT_VALIDATOR}" AND IS_DIRECTORY "${DELEARNER_V2_1_LEARNING_DAY_FIXTURE_DIR}")
    add_test(
        NAME TestV2_1LearningDayContractFixtures
        COMMAND "${PYTHON3_EXECUTABLE}" "${DELEARNER_CONTRACT_VALIDATOR}"
                --fixture-dir "${DELEARNER_V2_1_LEARNING_DAY_FIXTURE_DIR}"
                --fixture-files learning-day-events.json
    )
else()
    message(WARNING "Root contract 2.1 learning-day fixture is unavailable; TestV2_1LearningDayContractFixtures was not registered.")
endif()

if(PYTHON3_EXECUTABLE AND EXISTS "${DELEARNER_CONTRACT_VALIDATOR}" AND IS_DIRECTORY "${DELEARNER_V2_WORD_GROUP_FIXTURE_DIR}")
    add_test(
        NAME TestV2WordGroupContractFixtures
        COMMAND "${PYTHON3_EXECUTABLE}" "${DELEARNER_CONTRACT_VALIDATOR}"
                --fixture-dir "${DELEARNER_V2_WORD_GROUP_FIXTURE_DIR}"
                --fixture-files word-and-group-events.json
    )
else()
    message(WARNING "Root contract 2.0 Word/Group fixture is unavailable; TestV2WordGroupContractFixtures was not registered.")
endif()

find_program(DELEARNER_QMLTESTRUNNER qmltestrunner HINTS "${QT6_INSTALL_PREFIX}/bin")
if(DELEARNER_QMLTESTRUNNER AND NOT CMAKE_CROSSCOMPILING)
    foreach(component IN ITEMS Onboarding SyncStatus AuthSyncPresentation WordEditor WordDetails Groups Words BottomNavigation)
        add_test(NAME Test${component}Ui
            COMMAND "${DELEARNER_QMLTESTRUNNER}" -input "${CMAKE_CURRENT_SOURCE_DIR}/qml/tst_${component}.qml"
                    -platform offscreen)
        set_tests_properties(Test${component}Ui PROPERTIES
            ENVIRONMENT "QT_QUICK_CONTROLS_STYLE=Basic")
    endforeach()

    # The iOS style sets its own horizontal delegate padding and background.
    add_test(NAME TestSwipeWordCardsUi
        COMMAND "${DELEARNER_QMLTESTRUNNER}"
                -input "${CMAKE_CURRENT_SOURCE_DIR}/qml/tst_SwipeWordCards.qml"
                -platform offscreen)
    set_tests_properties(TestSwipeWordCardsUi PROPERTIES
        ENVIRONMENT "QT_QUICK_CONTROLS_STYLE=iOS")

    add_test(NAME TestProfileUi
        COMMAND "${DELEARNER_QMLTESTRUNNER}"
                -input "${CMAKE_CURRENT_SOURCE_DIR}/qml/tst_Profile.qml"
                -platform offscreen)
    set_tests_properties(TestProfileUi PROPERTIES
        ENVIRONMENT "QT_QUICK_CONTROLS_STYLE=Basic")

    add_test(NAME TestHomeUi
        COMMAND "${DELEARNER_QMLTESTRUNNER}"
                -input "${CMAKE_CURRENT_SOURCE_DIR}/qml/tst_Home.qml"
                -platform offscreen)
    set_tests_properties(TestHomeUi PROPERTIES
        ENVIRONMENT "QT_QUICK_CONTROLS_STYLE=Basic")

    add_test(NAME TestResponsiveShellUi
        COMMAND "${DELEARNER_QMLTESTRUNNER}"
                -input "${CMAKE_CURRENT_SOURCE_DIR}/qml/tst_ResponsiveShell.qml"
                -platform offscreen)
    set_tests_properties(TestResponsiveShellUi PROPERTIES
        ENVIRONMENT "QT_QUICK_CONTROLS_STYLE=Basic")
endif()

if(NOT CMAKE_CROSSCOMPILING)
    find_package(Python3 REQUIRED COMPONENTS Interpreter)
    qt_add_executable(TestApiTransport TestApiTransport.cpp)
    target_link_libraries(TestApiTransport PRIVATE delearner_core)
    add_test(NAME TestApiTransport COMMAND "${Python3_EXECUTABLE}"
        "${CMAKE_CURRENT_SOURCE_DIR}/api_transport.py" $<TARGET_FILE:TestApiTransport>
        $<$<CONFIG:Debug>:--debug>)
endif()

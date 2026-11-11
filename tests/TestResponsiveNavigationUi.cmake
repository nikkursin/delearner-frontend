if(NOT EXISTS "${MAIN_QML}")
    message(FATAL_ERROR "Main.qml was not found: ${MAIN_QML}")
endif()

if(NOT EXISTS "${APP_PAGE_QML}")
    message(FATAL_ERROR "DLAppPage.qml was not found: ${APP_PAGE_QML}")
endif()

if(NOT EXISTS "${BOTTOM_NAVIGATION_QML}")
    message(FATAL_ERROR "DLBottomNavigation.qml was not found: ${BOTTOM_NAVIGATION_QML}")
endif()

if(NOT EXISTS "${APP_CONFIG_JSON}")
    message(FATAL_ERROR "Felgo application config was not found: ${APP_CONFIG_JSON}")
endif()

if(NOT EXISTS "${IOS_INFO_PLIST}")
    message(FATAL_ERROR "iOS application plist was not found: ${IOS_INFO_PLIST}")
endif()

file(READ "${MAIN_QML}" main_qml)
file(READ "${APP_PAGE_QML}" app_page_qml)
file(READ "${BOTTOM_NAVIGATION_QML}" bottom_navigation_qml)
file(READ "${APP_CONFIG_JSON}" app_config_json)
file(READ "${IOS_INFO_PLIST}" ios_info_plist)

string(FIND "${app_config_json}" "\"orientation\": \"auto\"" auto_orientation_position)
if(auto_orientation_position EQUAL -1)
    message(FATAL_ERROR "Felgo application configuration does not allow viewport orientation changes")
endif()

foreach(required_orientation
        "UIInterfaceOrientationPortrait"
        "UIInterfaceOrientationLandscapeLeft"
        "UIInterfaceOrientationLandscapeRight")
    string(FIND "${ios_info_plist}" "${required_orientation}" orientation_position)
    if(orientation_position EQUAL -1)
        message(FATAL_ERROR "iOS application metadata is missing: ${required_orientation}")
    endif()
endforeach()

foreach(required_root_window_snippet
        "visibility: manageMobileViewport ? Window.FullScreen : Window.AutomaticVisibility"
        "app.Screen.orientation === Qt.LandscapeOrientation"
        "app.Screen.orientation === Qt.InvertedLandscapeOrientation"
        "value: app.mobileViewportWidth"
        "value: app.mobileViewportHeight")
    string(FIND "${main_qml}" "${required_root_window_snippet}" snippet_position)
    if(snippet_position EQUAL -1)
        message(FATAL_ERROR "Responsive root window is missing: ${required_root_window_snippet}")
    endif()
endforeach()

foreach(required_app_page_snippet
        "DLBottomNavigation {"
        "activeTab: root.activeTab"
        "bottomInset: root.safeAreaBottom"
        "leftInset: root.safeAreaLeft"
        "rightInset: root.safeAreaRight"
        "appStateManager.goWordsPage()"
        "appStateManager.goGroupsPage()"
        "appStateManager.goAddEditWordPage()"
        "appStateManager.goQuizHomePage()"
        "appStateManager.goHomePage()")
    string(FIND "${app_page_qml}" "${required_app_page_snippet}" snippet_position)
    if(snippet_position EQUAL -1)
        message(FATAL_ERROR "Responsive navigation shell is missing: ${required_app_page_snippet}")
    endif()
endforeach()

foreach(required_navigation_snippet
        "Canvas {"
        "context.bezierCurveTo"
        "navigationBodyHeight: centerButtonDiameter"
        "implicitHeight: shelfTop + navigationBodyHeight + Math.max(0, bottomInset)"
        "availableWidth: Math.max(0, width - Math.max(0, leftInset) - Math.max(0, rightInset))"
        "navigationContentWidth: Math.min(availableWidth, 720)"
        "destinationRequested(\"add\")"
        "root.activeTab === destination"
        "destination: \"home\""
        "destination: \"quiz\""
        "destination: \"words\""
        "destination: \"groups\"")
    string(FIND "${bottom_navigation_qml}" "${required_navigation_snippet}" snippet_position)
    if(snippet_position EQUAL -1)
        message(FATAL_ERROR "Bottom navigation is missing: ${required_navigation_snippet}")
    endif()
endforeach()

foreach(required_accessibility_snippet
        "label: \"Home\""
        "label: \"Quiz\""
        "label: \"Words\""
        "label: \"Groups\""
        "Accessible.name: label")
    string(FIND "${bottom_navigation_qml}" "${required_accessibility_snippet}" snippet_position)
    if(snippet_position EQUAL -1)
        message(FATAL_ERROR "Approved navigation accessibility is missing: ${required_accessibility_snippet}")
    endif()
endforeach()

foreach(forbidden_profile_destination "destination: \"settings\"" "label: \"Profile\"")
    string(FIND "${bottom_navigation_qml}" "${forbidden_profile_destination}" snippet_position)
    if(NOT snippet_position EQUAL -1)
        message(FATAL_ERROR "Profile remains a bottom-navigation destination: ${forbidden_profile_destination}")
    endif()
endforeach()

string(FIND "${bottom_navigation_qml}" "destination: \"home\"" home_position)
string(FIND "${bottom_navigation_qml}" "destination: \"quiz\"" quiz_position)
string(FIND "${bottom_navigation_qml}" "destination: \"words\"" words_position)
string(FIND "${bottom_navigation_qml}" "destination: \"groups\"" groups_position)
if(NOT home_position LESS quiz_position OR NOT quiz_position LESS words_position OR NOT words_position LESS groups_position)
    message(FATAL_ERROR "Bottom navigation destinations are not ordered Home, Quiz, Words, Groups around the center Add action")
endif()

message(STATUS "Responsive bottom navigation UI checks passed")

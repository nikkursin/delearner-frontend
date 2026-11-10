if(NOT EXISTS "${APP_PAGE_QML}")
    message(FATAL_ERROR "DLAppPage.qml was not found: ${APP_PAGE_QML}")
endif()

if(NOT EXISTS "${BOTTOM_NAVIGATION_QML}")
    message(FATAL_ERROR "DLBottomNavigation.qml was not found: ${BOTTOM_NAVIGATION_QML}")
endif()

file(READ "${APP_PAGE_QML}" app_page_qml)
file(READ "${BOTTOM_NAVIGATION_QML}" bottom_navigation_qml)

foreach(required_app_page_snippet
        "DLBottomNavigation {"
        "activeTab: root.activeTab"
        "bottomInset: root.safeAreaBottom"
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
        "navigationContentWidth: Math.min(width, 720)"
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

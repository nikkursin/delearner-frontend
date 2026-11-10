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
        "appStateManager.goSettingsPage()")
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
        "destination: \"words\""
        "destination: \"groups\""
        "destination: \"quiz\""
        "destination: \"settings\"")
    string(FIND "${bottom_navigation_qml}" "${required_navigation_snippet}" snippet_position)
    if(snippet_position EQUAL -1)
        message(FATAL_ERROR "Bottom navigation is missing: ${required_navigation_snippet}")
    endif()
endforeach()

foreach(forbidden_route_label "Home")
    string(FIND "${bottom_navigation_qml}" "${forbidden_route_label}" label_position)
    if(NOT label_position EQUAL -1)
        message(FATAL_ERROR "Out-of-scope route was introduced: ${forbidden_route_label}")
    endif()
endforeach()

foreach(required_profile_destination_snippet
        "label: \"Profile\""
        "profile_icon.svg"
        "Accessible.name: label")
    string(FIND "${bottom_navigation_qml}" "${required_profile_destination_snippet}" snippet_position)
    if(snippet_position EQUAL -1)
        message(FATAL_ERROR "Profile destination is missing: ${required_profile_destination_snippet}")
    endif()
endforeach()

message(STATUS "Responsive bottom navigation UI checks passed")

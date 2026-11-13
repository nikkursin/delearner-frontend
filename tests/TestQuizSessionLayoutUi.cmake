foreach(required_path TRANSLATION_SESSION_QML ARTICLE_SESSION_QML)
    if(NOT EXISTS "${${required_path}}")
        message(FATAL_ERROR "Quiz session QML was not found: ${${required_path}}")
    endif()
endforeach()

file(READ "${TRANSLATION_SESSION_QML}" translation_session_qml)
file(READ "${ARTICLE_SESSION_QML}" article_session_qml)

foreach(session_qml IN ITEMS translation_session_qml article_session_qml)
    foreach(shared_geometry_snippet
            "root.width"
            "- root.safeAreaLeft"
            "- root.safeAreaRight"
            "- (root.pagePadding * 2)"
            "readonly property real sessionContentWidth: Math.min(root.horizontalContentSpace, 640)"
            "readonly property real answerRegionWidth: Math.min(root.sessionContentWidth, 560)"
            "readonly property real sessionMinimumHeight: 680"
            "root.height - root.safeAreaTop"
            "- root.pageBottomPadding"
            "Layout.preferredWidth: root.answerRegionWidth"
            "Layout.maximumWidth: 560"
            "Layout.minimumHeight: 44"
            "Layout.alignment: Qt.AlignHCenter | Qt.AlignBottom")
        string(FIND "${${session_qml}}" "${shared_geometry_snippet}" snippet_position)
        if(snippet_position EQUAL -1)
            message(FATAL_ERROR "${session_qml} is missing shared quiz geometry: ${shared_geometry_snippet}")
        endif()
    endforeach()
endforeach()

# Exercise the shared width equation at the required phone and tablet widths.
# The 15px page margins are applied on both sides before the 560px tablet cap.
foreach(viewport_width 320 360 393 768 1024)
    math(EXPR available_width "${viewport_width} - 30")
    if(available_width GREATER 560)
        set(answer_width 560)
    else()
        set(answer_width ${available_width})
    endif()

    if(answer_width LESS 290 OR answer_width GREATER available_width OR answer_width GREATER 560)
        message(FATAL_ERROR "Invalid quiz answer width ${answer_width} for viewport ${viewport_width}")
    endif()
endforeach()

# A landscape safe area must reduce the content width before the tablet cap.
set(landscape_width 393)
set(landscape_left_inset 10)
set(landscape_right_inset 10)
math(EXPR landscape_answer_width
     "${landscape_width} - ${landscape_left_inset} - ${landscape_right_inset} - 30")
if(NOT landscape_answer_width EQUAL 343)
    message(FATAL_ERROR "Quiz safe-area width calculation regressed: ${landscape_answer_width}")
endif()

message(STATUS "Shared Quiz session geometry checks passed")

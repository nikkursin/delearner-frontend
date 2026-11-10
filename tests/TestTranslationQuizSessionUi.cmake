if(NOT EXISTS "${TRANSLATION_SESSION_QML}")
    message(FATAL_ERROR "DLTranslationQuizSessionPage.qml was not found: ${TRANSLATION_SESSION_QML}")
endif()

file(READ "${TRANSLATION_SESSION_QML}" translation_session_qml)

foreach(required_session_snippet
        "showBottomNavigation: false"
        "pageBackground: \"#f5f5f5\""
        "titleText: \"Translation\""
        "if (Boolean(question.isAnswered))"
        "return total > 0 ? Math.max(0, Math.min(1, number / total)) : 0"
        "text: (root.progress.number || 0) + \" of \" + (root.progress.total || 0)"
        "model: root.question.options || []"
        "objectName: \"translationOption_\" + text"
        "enabled: !Boolean(root.question.isAnswered)"
        "question.answer === option"
        "question.selectedAnswer === option"
        "visible: Boolean(root.question.isAnswered)"
        "root.question.isCorrect ? root.success : root.error"
        "appStateManager.nextQuizQuestion()"
        "appStateManager.resetQuiz()")
    string(FIND "${translation_session_qml}" "${required_session_snippet}" snippet_position)
    if(snippet_position EQUAL -1)
        message(FATAL_ERROR "Translation Quiz session UI is missing: ${required_session_snippet}")
    endif()
endforeach()

string(FIND "${translation_session_qml}" "activeTab: \"quiz\"" bottom_navigation_position)
if(NOT bottom_navigation_position EQUAL -1)
    message(FATAL_ERROR "Translation Quiz session must stay distraction-free without the bottom navigation")
endif()

message(STATUS "Translation Quiz session UI checks passed")

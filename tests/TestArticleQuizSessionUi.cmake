if(NOT EXISTS "${ARTICLE_SESSION_QML}")
    message(FATAL_ERROR "DLArticleQuizSessionPage.qml was not found: ${ARTICLE_SESSION_QML}")
endif()

file(READ "${ARTICLE_SESSION_QML}" article_session_qml)

foreach(required_session_snippet
        "showBottomNavigation: false"
        "pageBackground: \"#f5f5f5\""
        "titleText: \"Article\""
        "return total > 0 ? Math.max(0, Math.min(1, number / total)) : 0"
        "text: (root.progress.number || 0) + \" of \" + (root.progress.total || 0)"
        "model: root.question.options || [\"der\", \"die\", \"das\", \"Plural\"]"
        "objectName: \"articleOption_\" + text"
        "enabled: !Boolean(root.question.isAnswered)"
        "if (Boolean(question.isAnswered))"
        "question.answer === article"
        "question.selectedAnswer === article"
        "appStateManager.nextQuizQuestion()"
        "appStateManager.resetQuiz()")
    string(FIND "${article_session_qml}" "${required_session_snippet}" snippet_position)
    if(snippet_position EQUAL -1)
        message(FATAL_ERROR "Article Quiz session UI is missing: ${required_session_snippet}")
    endif()
endforeach()

foreach(required_article_label
        "\"der\": \"#191fc4\""
        "\"die\": \"#c9009b\""
        "\"das\": \"#00b62a\""
        "\"Plural\": \"#c97500\"")
    string(FIND "${article_session_qml}" "${required_article_label}" label_position)
    if(label_position EQUAL -1)
        message(FATAL_ERROR "Article Quiz session is missing the article treatment: ${required_article_label}")
    endif()
endforeach()

string(FIND "${article_session_qml}" "activeTab: \"quiz\"" bottom_navigation_position)
if(NOT bottom_navigation_position EQUAL -1)
    message(FATAL_ERROR "Article Quiz session must stay distraction-free without the bottom navigation")
endif()

message(STATUS "Article Quiz session UI checks passed")

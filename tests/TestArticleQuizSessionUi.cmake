if(NOT EXISTS "${ARTICLE_SESSION_QML}")
    message(FATAL_ERROR "DLArticleQuizSessionPage.qml was not found: ${ARTICLE_SESSION_QML}")
endif()

file(READ "${ARTICLE_SESSION_QML}" article_session_qml)

foreach(required_session_snippet
        "showBottomNavigation: false"
        "pageBackground: \"#f5f5f5\""
        "pageBottomPadding: root.safeAreaBottom + 20"
        "titleText: \"Article\""
        "objectName: \"articleQuizSessionLayout\""
        "objectName: \"articleQuizPromptStage\""
        "objectName: \"articleQuizFlexibleSpacer\""
        "objectName: \"articleQuizAnswerRegion\""
        "readonly property real sessionContentWidth: Math.min(root.horizontalContentSpace, 640)"
        "readonly property real answerRegionWidth: Math.min(root.sessionContentWidth, 560)"
        "Layout.preferredWidth: root.answerRegionWidth"
        "Layout.alignment: Qt.AlignHCenter | Qt.AlignBottom"
        "Layout.minimumHeight: 44"
        "Layout.preferredHeight: root.optionTargetHeight"
        "Layout.preferredHeight: 104"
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

string(FIND "${article_session_qml}" "objectName: \"articleQuizPromptStage\"" prompt_stage_position)
string(FIND "${article_session_qml}" "objectName: \"articleQuizFlexibleSpacer\"" flexible_spacer_position)
string(FIND "${article_session_qml}" "objectName: \"articleQuizAnswerRegion\"" answer_region_position)
if(prompt_stage_position EQUAL -1 OR flexible_spacer_position EQUAL -1 OR
   answer_region_position EQUAL -1 OR
   NOT prompt_stage_position LESS flexible_spacer_position OR
   NOT flexible_spacer_position LESS answer_region_position)
    message(FATAL_ERROR "Article Quiz prompt and flexible space must precede the bottom answer region")
endif()

string(FIND "${article_session_qml}" "text: root.nounWithoutArticle(root.question.prompt || \"\")" noun_only_position)
if(noun_only_position EQUAL -1)
    message(FATAL_ERROR "Article Quiz prompt must continue hiding the answer article")
endif()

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

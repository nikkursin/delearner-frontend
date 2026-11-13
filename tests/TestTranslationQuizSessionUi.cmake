if(NOT EXISTS "${TRANSLATION_SESSION_QML}")
    message(FATAL_ERROR "DLTranslationQuizSessionPage.qml was not found: ${TRANSLATION_SESSION_QML}")
endif()

file(READ "${TRANSLATION_SESSION_QML}" translation_session_qml)

foreach(required_session_snippet
        "showBottomNavigation: false"
        "pageBackground: \"#f5f5f5\""
        "pageBottomPadding: root.safeAreaBottom + 20"
        "titleText: \"Translation\""
        "objectName: \"translationQuizSessionLayout\""
        "objectName: \"translationQuizPromptStage\""
        "objectName: \"translationQuizFlexibleSpacer\""
        "objectName: \"translationQuizAnswerRegion\""
        "readonly property real sessionContentWidth: Math.min(root.horizontalContentSpace, 640)"
        "readonly property real answerRegionWidth: Math.min(root.sessionContentWidth, 560)"
        "Layout.preferredWidth: root.answerRegionWidth"
        "Layout.alignment: Qt.AlignHCenter | Qt.AlignBottom"
        "Layout.minimumHeight: 44"
        "Layout.preferredHeight: 104"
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

string(FIND "${translation_session_qml}" "objectName: \"translationQuizPromptStage\"" prompt_stage_position)
string(FIND "${translation_session_qml}" "objectName: \"translationQuizFlexibleSpacer\"" flexible_spacer_position)
string(FIND "${translation_session_qml}" "objectName: \"translationQuizAnswerRegion\"" answer_region_position)
if(prompt_stage_position EQUAL -1 OR flexible_spacer_position EQUAL -1 OR
   answer_region_position EQUAL -1 OR
   NOT prompt_stage_position LESS flexible_spacer_position OR
   NOT flexible_spacer_position LESS answer_region_position)
    message(FATAL_ERROR "Translation Quiz prompt and flexible space must precede the bottom answer region")
endif()

foreach(forbidden_clipping_snippet
        "maximumLineCount"
        "elide: Text.ElideRight")
    string(FIND "${translation_session_qml}" "${forbidden_clipping_snippet}" clipping_position)
    if(NOT clipping_position EQUAL -1)
        message(FATAL_ERROR "Translation Quiz must not clip wrapped prompt/options with: ${forbidden_clipping_snippet}")
    endif()
endforeach()

string(FIND "${translation_session_qml}" "activeTab: \"quiz\"" bottom_navigation_position)
if(NOT bottom_navigation_position EQUAL -1)
    message(FATAL_ERROR "Translation Quiz session must stay distraction-free without the bottom navigation")
endif()

message(STATUS "Translation Quiz session UI checks passed")

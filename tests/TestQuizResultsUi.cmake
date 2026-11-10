if(NOT EXISTS "${QUIZ_RESULTS_QML}")
    message(FATAL_ERROR "DLQuizResultsPage.qml was not found: ${QUIZ_RESULTS_QML}")
endif()

file(READ "${QUIZ_RESULTS_QML}" quiz_results_qml)

foreach(required_result_snippet
        "showBottomNavigation: false"
        "return accuracy <= 40 ? \"practice\" : (accuracy <= 80 ? \"good\" : \"excellent\")"
        "practice: \"Keep Practicing\""
        "good: \"Good Job!\""
        "excellent: \"Excellent!\""
        "text: root.accuracy + \"%\""
        "value: String(root.correctCount)"
        "value: String(root.wrongCount)"
        "visible: root.accuracy <= 80"
        "appStateManager.retryQuiz()"
        "appStateManager.goQuizHomePage()")
    string(FIND "${quiz_results_qml}" "${required_result_snippet}" snippet_position)
    if(snippet_position EQUAL -1)
        message(FATAL_ERROR "Shared Quiz results UI is missing: ${required_result_snippet}")
    endif()
endforeach()

foreach(obsolete_result_snippet
        "Well Done!"
        "Good Practice"
        "New Quiz"
        "appStateManager.goQuizSetupPage")
    string(FIND "${quiz_results_qml}" "${obsolete_result_snippet}" snippet_position)
    if(NOT snippet_position EQUAL -1)
        message(FATAL_ERROR "Shared Quiz results UI still contains obsolete behavior: ${obsolete_result_snippet}")
    endif()
endforeach()

message(STATUS "Shared Quiz results UI checks passed")

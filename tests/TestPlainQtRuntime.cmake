foreach(required_file ROOT_CMAKE MAIN_CPP MAIN_QML APP_PAGE_QML)
    if(NOT EXISTS "${${required_file}}")
        message(FATAL_ERROR "Required runtime source was not found: ${${required_file}}")
    endif()
endforeach()

file(READ "${ROOT_CMAKE}" root_cmake)
file(READ "${MAIN_CPP}" main_cpp)
file(READ "${MAIN_QML}" main_qml)
file(READ "${APP_PAGE_QML}" app_page_qml)

foreach(required_cmake_snippet
        "find_package(Qt6 REQUIRED COMPONENTS"
        "qt_add_executable(delearner"
        "qt_add_qml_module(delearner"
        "Qt6::Qml"
        "Qt6::Quick"
        "Qt6::QuickControls2"
        "Qt6::Svg")
    string(FIND "${root_cmake}" "${required_cmake_snippet}" snippet_position)
    if(snippet_position EQUAL -1)
        message(FATAL_ERROR "Plain-Qt build graph is missing: ${required_cmake_snippet}")
    endif()
endforeach()

foreach(required_cpp_snippet
        "QGuiApplication app(argc, argv)"
        "QQmlApplicationEngine engine"
        "DLSafeArea safeArea"
        "setContextProperty(\"DLSafeArea\", &safeArea)"
        "objectCreationFailed"
        "engine.loadFromModule(\"delearner\", \"Main\")")
    string(FIND "${main_cpp}" "${required_cpp_snippet}" snippet_position)
    if(snippet_position EQUAL -1)
        message(FATAL_ERROR "Plain-Qt bootstrap is missing: ${required_cpp_snippet}")
    endif()
endforeach()

foreach(required_qml_snippet
        "Window {"
        "Number(DLSafeArea.top)"
        "Number(DLSafeArea.bottom)"
        "Number(DLSafeArea.left)"
        "Number(DLSafeArea.right)")
    string(FIND "${main_qml}" "${required_qml_snippet}" snippet_position)
    if(snippet_position EQUAL -1)
        message(FATAL_ERROR "Plain-Qt root window is missing: ${required_qml_snippet}")
    endif()
endforeach()

string(FIND "${app_page_qml}" "Number(DLSafeArea[edge])" safe_area_position)
if(safe_area_position EQUAL -1)
    message(FATAL_ERROR "Shared application page does not use DLSafeArea")
endif()

foreach(forbidden_snippet
        "find_package(Felgo"
        "felgo_configure_executable"
        "target_link_libraries(delearner PRIVATE Felgo"
        "FelgoApplication"
        "import Felgo"
        "NativeUtils")
    string(FIND "${root_cmake}${main_cpp}${main_qml}${app_page_qml}"
           "${forbidden_snippet}" snippet_position)
    if(NOT snippet_position EQUAL -1)
        message(FATAL_ERROR "Active runtime still contains framework dependency: ${forbidden_snippet}")
    endif()
endforeach()

message(STATUS "Plain-Qt runtime checks passed")

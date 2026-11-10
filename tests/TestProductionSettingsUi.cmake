if(NOT EXISTS "${SETTINGS_QML}")
    message(FATAL_ERROR "Profile QML not found: ${SETTINGS_QML}")
endif()

if(NOT EXISTS "${BOTTOM_NAVIGATION_QML}")
    message(FATAL_ERROR "Bottom navigation QML not found: ${BOTTOM_NAVIGATION_QML}")
endif()

file(READ "${SETTINGS_QML}" profile_qml)
file(READ "${BOTTOM_NAVIGATION_QML}" bottom_navigation_qml)

set(hidden_file_transfer_markers
    "Sync requested."
    ".devocab"
    "Backup / Import / Export"
    "Export vocabulary database"
    "Import and replace"
    "Import and merge"
    "exportVocabularyDatabase"
    "importDatabaseReplace"
    "importDatabaseMerge"
)

foreach(marker IN LISTS hidden_file_transfer_markers)
    string(FIND "${profile_qml}" "${marker}" marker_position)
    if(NOT marker_position EQUAL -1)
        message(FATAL_ERROR "Production Profile still exposes file transfer marker: ${marker}")
    endif()
endforeach()

set(required_reference_features
    "Account Info"
    "Sounds"
    "Notifications"
    "About Us"
    "Share with Friends"
    "Help & Support"
    "Coming soon"
)

foreach(marker IN LISTS required_reference_features)
    string(FIND "${profile_qml}" "${marker}" marker_position)
    if(marker_position EQUAL -1)
        message(FATAL_ERROR "Profile is missing a clearly unavailable reference row: ${marker}")
    endif()
endforeach()

set(required_profile_markers
    "text: \"Profile\""
    "profileAccountHeader"
    "profileBackAction"
    "appStateManager.goHomePage()"
    "appStateManager.accountEmail"
    "profileStatisticsSection"
    "profileSynchronizationSection"
    "profileAccountSection"
    "profileDataSection"
    "radius: 22"
    "appStateManager.syncStatus"
    "appStateManager.syncError"
    "appStateManager.syncBusy"
    "manualSyncAction"
    "requestManualSync"
    "deleteAllAction"
    "deleteAllConfirmation"
    "appStateManager.deleteAllData()"
    "signOutAction"
    "signOutConfirmation"
    "appStateManager.signOut()"
    "signInAgainAction"
    "reauthentication_required"
    "appStateManager.beginReauthentication()"
    "Your sign-in expired. Your changes are saved on this device. Sign in again to sync."
)

foreach(marker IN LISTS required_profile_markers)
    string(FIND "${profile_qml}" "${marker}" marker_position)
    if(marker_position EQUAL -1)
        message(FATAL_ERROR "Required Profile behavior or presentation is missing: ${marker}")
    endif()
endforeach()

string(FIND "${profile_qml}" "text: \"Settings\"" old_heading_position)
if(NOT old_heading_position EQUAL -1)
    message(FATAL_ERROR "Profile page still has the old Settings heading")
endif()

string(FIND "${bottom_navigation_qml}" "label: \"Profile\"" profile_label_position)
if(NOT profile_label_position EQUAL -1)
    message(FATAL_ERROR "Bottom navigation still exposes Profile")
endif()

string(FIND "${bottom_navigation_qml}" "label: \"Settings\"" old_label_position)
if(NOT old_label_position EQUAL -1)
    message(FATAL_ERROR "Bottom navigation still exposes the Settings label")
endif()

message(STATUS "Production Profile UI checks passed")

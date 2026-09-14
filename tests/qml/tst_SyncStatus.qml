import QtQuick
import QtTest
import "../../qml/Components"

TestCase {
    id: testCase
    name: "SyncStatus"
    visible: true
    when: windowShown
    width: 400
    height: 400

    Component {
        id: statusComponent
        DLSyncStatus { width: 240; status: "Sync runs automatically."; error: ""; busy: false }
    }

    function test_activityAndPersistentError() {
        var view = createTemporaryObject(statusComponent, testCase)
        var activity = findChild(view, "syncActivity")
        var error = findChild(view, "syncErrorText")
        compare(activity.visible, false)
        compare(error.visible, false)
        view.busy = true
        view.status = "Syncing…"
        compare(activity.running, true)
        compare(findChild(view, "syncStatusText").text, "Syncing…")
        view.busy = false
        view.error = "Could not sync. Your changes remain on this device."
        compare(error.visible, true)
        tryVerify(function() { return error.implicitHeight > 20 }) // The full message wraps at phone width.
        wait(4300) // Unlike the old transient Settings toast, failures do not expire.
        compare(error.visible, true)
        view.busy = true
        compare(error.visible, true)
        view.error = ""
        view.busy = false
        view.status = "Sync runs automatically."
        compare(error.visible, false)
        compare(activity.visible, false)
    }
}

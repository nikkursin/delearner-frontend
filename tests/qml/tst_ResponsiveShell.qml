import QtQuick
import QtTest
import "../../qml/Views"

TestCase {
    id: tests

    name: "ResponsiveShell"
    when: windowShown
    width: 1440
    height: 900
    visible: true

    Component {
        id: pageComponent

        DLAppPage {
            title: "Geometry"
            activeTab: "home"
        }
    }

    function viewportData() {
        return [
            {tag: "phone-portrait", width: 393, height: 852, top: 59, bottom: 34, left: 0, right: 0},
            {tag: "phone-landscape", width: 852, height: 393, top: 0, bottom: 21, left: 59, right: 59},
            {tag: "ipad-portrait", width: 1024, height: 1366, top: 24, bottom: 20, left: 0, right: 0},
            {tag: "ipad-landscape", width: 1366, height: 1024, top: 24, bottom: 20, left: 0, right: 0},
            {tag: "wide-desktop", width: 1440, height: 900, top: 0, bottom: 0, left: 0, right: 0}
        ]
    }

    function test_viewportGeometry_data() {
        return viewportData()
    }

    function test_viewportGeometry(data) {
        var page = createTemporaryObject(pageComponent, tests, {
            width: data.width,
            height: data.height,
            safeAreaInsetsOverride: {
                top: data.top,
                bottom: data.bottom,
                left: data.left,
                right: data.right
            }
        })
        verify(page !== null)
        wait(50)

        var navigation = findChild(page, "bottomNavigation")
        var flickable = findChild(page, "pageFlickable")
        verify(navigation !== null)
        verify(flickable !== null)

        compare(page.safeAreaTop, data.top)
        compare(page.safeAreaBottom, data.bottom)
        compare(page.safeAreaLeft, data.left)
        compare(page.safeAreaRight, data.right)
        compare(flickable.width, data.width)
        compare(flickable.contentWidth, flickable.width)
        compare(navigation.width, data.width)
        compare(navigation.height, navigation.implicitHeight)
        compare(navigation.navigationContentWidth,
                Math.min(data.width - data.left - data.right, 720))
        compare(navigation.mapToItem(page, 0, 0).y + navigation.height, page.height)
        compare(flickable.mapToItem(page, 0, flickable.height).y,
                navigation.mapToItem(page, 0, 0).y)
    }

    function test_rotationReflowsSharedShell() {
        var page = createTemporaryObject(pageComponent, tests, {
            width: 393,
            height: 852,
            safeAreaInsetsOverride: {top: 59, bottom: 34, left: 0, right: 0}
        })
        verify(page !== null)
        wait(50)

        var navigation = findChild(page, "bottomNavigation")
        var flickable = findChild(page, "pageFlickable")
        compare(navigation.width, 393)

        page.width = 852
        page.height = 393
        page.safeAreaInsetsOverride = {top: 0, bottom: 21, left: 59, right: 59}
        wait(50)

        compare(navigation.width, 852)
        compare(navigation.navigationContentWidth, 720)
        compare(navigation.navigationContentLeft, 66)
        compare(flickable.contentWidth, 852)
        compare(navigation.mapToItem(page, 0, 0).y + navigation.height, 393)
        compare(flickable.mapToItem(page, 0, flickable.height).y,
                navigation.mapToItem(page, 0, 0).y)
    }
}

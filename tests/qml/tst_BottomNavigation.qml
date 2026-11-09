import QtQuick
import QtTest
import "../../qml/Components"

TestCase {
    id: tests

    name: "BottomNavigation"
    when: windowShown
    width: 1024
    height: 768
    visible: true

    Component {
        id: navigationComponent

        DLBottomNavigation {}
    }

    function test_responsiveSafeArea_data() {
        return [
            {tag: "phone-with-home-indicator", width: 393, bottomInset: 34},
            {tag: "phone-without-inset", width: 360, bottomInset: 0},
            {tag: "tablet", width: 1024, bottomInset: 20}
        ]
    }

    function test_responsiveSafeArea(data) {
        var navigation = createTemporaryObject(navigationComponent, tests, {
            width: data.width,
            bottomInset: data.bottomInset
        })
        navigation.height = navigation.implicitHeight
        wait(50)

        compare(navigation.navigationBodyHeight, navigation.centerButtonDiameter)
        compare(navigation.implicitHeight,
                navigation.shelfTop + navigation.navigationBodyHeight + data.bottomInset)
        compare(navigation.navigationContentWidth, Math.min(data.width, 720))

        var wordsItem = findChild(navigation, "navigation-words")
        var addButton = findChild(navigation, "navigation-add")
        verify(wordsItem !== null)
        verify(addButton !== null)
        compare(wordsItem.height, navigation.navigationBodyHeight)
        fuzzyCompare(wordsItem.mapToItem(navigation, 0, wordsItem.height).y,
                     navigation.height - data.bottomInset, 1)
        compare(addButton.y, 2)
    }
}

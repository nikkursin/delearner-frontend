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
            {tag: "phone-portrait", width: 393, height: 852, leftInset: 0, rightInset: 0, bottomInset: 34},
            {tag: "phone-landscape", width: 852, height: 393, leftInset: 59, rightInset: 59, bottomInset: 21},
            {tag: "ipad-portrait", width: 1024, height: 1366, leftInset: 0, rightInset: 0, bottomInset: 20},
            {tag: "ipad-landscape", width: 1366, height: 1024, leftInset: 0, rightInset: 0, bottomInset: 20},
            {tag: "wide-desktop", width: 1440, height: 900, leftInset: 0, rightInset: 0, bottomInset: 0}
        ]
    }

    function test_responsiveSafeArea(data) {
        var navigation = createTemporaryObject(navigationComponent, tests, {
            width: data.width,
            bottomInset: data.bottomInset,
            leftInset: data.leftInset,
            rightInset: data.rightInset
        })
        navigation.height = navigation.implicitHeight
        wait(50)

        compare(navigation.navigationBodyHeight, navigation.centerButtonDiameter)
        compare(navigation.implicitHeight,
                navigation.shelfTop + navigation.navigationBodyHeight + data.bottomInset)
        compare(navigation.availableWidth, data.width - data.leftInset - data.rightInset)
        compare(navigation.navigationContentWidth, Math.min(navigation.availableWidth, 720))
        compare(navigation.navigationContentLeft,
                data.leftInset + (navigation.availableWidth - navigation.navigationContentWidth) / 2)

        var homeItem = findChild(navigation, "navigation-home")
        var quizItem = findChild(navigation, "navigation-quiz")
        var wordsItem = findChild(navigation, "navigation-words")
        var groupsItem = findChild(navigation, "navigation-groups")
        var addButton = findChild(navigation, "navigation-add")
        verify(homeItem !== null)
        verify(quizItem !== null)
        verify(wordsItem !== null)
        verify(groupsItem !== null)
        verify(addButton !== null)
        compare(homeItem.Accessible.name, "Home")
        compare(quizItem.Accessible.name, "Quiz")
        compare(wordsItem.Accessible.name, "Words")
        compare(groupsItem.Accessible.name, "Groups")
        compare(addButton.Accessible.name, "Add Word")
        verify(findChild(navigation, "navigation-settings") === null)
        verify(homeItem.mapToItem(navigation, 0, 0).x >= data.leftInset)
        verify(homeItem.mapToItem(navigation, 0, 0).x < quizItem.mapToItem(navigation, 0, 0).x)
        verify(quizItem.mapToItem(navigation, quizItem.width, 0).x < addButton.mapToItem(navigation, 0, 0).x)
        verify(addButton.mapToItem(navigation, addButton.width, 0).x < wordsItem.mapToItem(navigation, 0, 0).x)
        verify(wordsItem.mapToItem(navigation, 0, 0).x < groupsItem.mapToItem(navigation, 0, 0).x)
        verify(groupsItem.mapToItem(navigation, groupsItem.width, 0).x <= data.width - data.rightInset + 1)
        compare(wordsItem.height, navigation.navigationBodyHeight)
        fuzzyCompare(wordsItem.mapToItem(navigation, 0, wordsItem.height).y,
                     navigation.height - data.bottomInset, 1)
        compare(addButton.mapToItem(navigation, 0, 0).y, 2)
    }

    function test_rotationRecomputesGeometry() {
        var navigation = createTemporaryObject(navigationComponent, tests, {
            width: 393,
            bottomInset: 34,
            leftInset: 0,
            rightInset: 0
        })
        navigation.height = navigation.implicitHeight
        wait(50)

        compare(navigation.navigationContentWidth, 393)
        compare(navigation.implicitHeight, 118)

        navigation.width = 852
        navigation.leftInset = 59
        navigation.rightInset = 59
        navigation.bottomInset = 21
        navigation.height = navigation.implicitHeight
        wait(50)

        compare(navigation.availableWidth, 734)
        compare(navigation.navigationContentWidth, 720)
        compare(navigation.navigationContentLeft, 66)
        compare(navigation.implicitHeight, 105)
    }
}

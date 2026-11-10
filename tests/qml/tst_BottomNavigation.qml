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
        verify(homeItem.x < quizItem.x)
        verify(quizItem.mapToItem(navigation, quizItem.width, 0).x < addButton.x)
        verify(addButton.x + addButton.width < wordsItem.mapToItem(navigation, 0, 0).x)
        verify(wordsItem.x < groupsItem.x)
        compare(wordsItem.height, navigation.navigationBodyHeight)
        fuzzyCompare(wordsItem.mapToItem(navigation, 0, wordsItem.height).y,
                     navigation.height - data.bottomInset, 1)
        compare(addButton.y, 2)
    }
}

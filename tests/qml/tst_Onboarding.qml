import QtQuick
import QtTest
import "../../qml/Views"

TestCase {
    id: testCase
    name: "Onboarding"
    visible: true
    when: windowShown
    width: 1024
    height: 1100

    Component {
        id: pageComponent
        DLOnboardingPage { width: 393; height: 852 }
    }
    SignalSpy { id: completion; signalName: "finished" }

    function test_completeThreeStages() {
        var page = createTemporaryObject(pageComponent, testCase)
        completion.target = page
        completion.clear()
        verify(page.loading)
        compare(findChild(page, "onboardingScroll").visible, false)
        tryCompare(page, "loading", false)
        var action = findChild(page, "continueButton")
        var skip = findChild(page, "skipButton")
        compare(page.stage, 0)
        verify(skip.enabled)
        mouseClick(action)
        compare(page.stage, 1)
        compare(completion.count, 0)
        mouseClick(action)
        compare(page.stage, 2)
        compare(skip.opacity, 0)
        verify(!skip.enabled)
        compare(action.text, "Get started")
        mouseClick(action)
        compare(completion.count, 1)
    }

    function test_skip_data() { return [{tag: "first", stage: 0}, {tag: "second", stage: 1}] }
    function test_skip(data) {
        var page = createTemporaryObject(pageComponent, testCase, {stage: data.stage})
        completion.target = page
        completion.clear()
        tryCompare(page, "loading", false)
        mouseClick(findChild(page, "skipButton"))
        compare(completion.count, 1)
    }

    function test_responsive_data() {
        return [
            {tag: "smallPhone", w: 320, h: 568},
            {tag: "phone", w: 393, h: 852},
            {tag: "landscape", w: 852, h: 393},
            {tag: "tablet", w: 1024, h: 1100}
        ]
    }
    function test_responsive(data) {
        var page = createTemporaryObject(pageComponent, testCase,
            {width: data.w, height: data.h, safeAreaTop: 44, safeAreaBottom: 34})
        tryCompare(page, "loading", false)
        var scroll = findChild(page, "onboardingScroll")
        compare(scroll.y, 44)
        compare(scroll.height, data.h - 78)
        compare(scroll.contentWidth, scroll.width)
        var action = findChild(page, "continueButton")
        var skip = findChild(page, "skipButton")
        verify(action.width > 0)
        verify(action.width <= Math.min(480, data.w - 48))
        verify(skip.mapToItem(page, 0, 0).y >= 44)
        scroll.contentY = Math.max(0, scroll.contentHeight - scroll.height)
        wait(0)
        var bottom = action.mapToItem(page, action.width, action.height)
        verify(bottom.x <= data.w)
        verify(bottom.y <= data.h - 34)
        completion.target = page
        completion.clear()
        mouseClick(action)
        compare(page.stage, 1)
        compare(completion.count, 0)
    }
}

#include <QtTest>

#include "Platform/DLSafeArea.h"

class TestDLSafeArea : public QObject
{
    Q_OBJECT

private slots:
    void desktopInsetsStartAtZero();
    void updatesAreNormalizedAndObservable();
    void convertsNativePixelsToLogicalCoordinates();
};

void TestDLSafeArea::desktopInsetsStartAtZero()
{
    DLSafeArea safeArea;

    QCOMPARE(safeArea.top(), 0.0);
    QCOMPARE(safeArea.right(), 0.0);
    QCOMPARE(safeArea.bottom(), 0.0);
    QCOMPARE(safeArea.left(), 0.0);
}

void TestDLSafeArea::updatesAreNormalizedAndObservable()
{
    DLSafeArea safeArea;
    QSignalSpy changedSpy(&safeArea, &DLSafeArea::insetsChanged);

    safeArea.setInsets(59.0, 10.0, 34.0, -5.0);

    QCOMPARE(changedSpy.count(), 1);
    QCOMPARE(safeArea.top(), 59.0);
    QCOMPARE(safeArea.right(), 10.0);
    QCOMPARE(safeArea.bottom(), 34.0);
    QCOMPARE(safeArea.left(), 0.0);

    safeArea.setInsets(59.0, 10.0, 34.0, 0.0);
    QCOMPARE(changedSpy.count(), 1);
}

void TestDLSafeArea::convertsNativePixelsToLogicalCoordinates()
{
    DLSafeArea safeArea;

    safeArea.setInsetsFromPixels(120, 24, 66, 12, 3.0);

    QCOMPARE(safeArea.top(), 40.0);
    QCOMPARE(safeArea.right(), 8.0);
    QCOMPARE(safeArea.bottom(), 22.0);
    QCOMPARE(safeArea.left(), 4.0);

    safeArea.setInsetsFromPixels(10, 20, 30, 40, 0.0);
    QCOMPARE(safeArea.top(), 10.0);
    QCOMPARE(safeArea.right(), 20.0);
    QCOMPARE(safeArea.bottom(), 30.0);
    QCOMPARE(safeArea.left(), 40.0);
}

QTEST_MAIN(TestDLSafeArea)

#include "TestDLSafeArea.moc"

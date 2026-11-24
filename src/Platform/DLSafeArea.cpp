#include "DLSafeArea.h"

#include <QtGlobal>

#if defined(Q_OS_ANDROID)
#include <QGuiApplication>
#include <QJniObject>
#include <QMetaObject>
#include <QPointer>
#include <QScreen>
#include <QWindow>
#include <QtCore/qcoreapplication_platform.h>
#include <jni.h>
#elif defined(Q_OS_IOS)
void DLInstallIosSafeAreaObserver(DLSafeArea* safeArea);
#endif

namespace {
qreal normalizedInset(qreal inset)
{
    return qMax(qreal(0.0), inset);
}

#if defined(Q_OS_ANDROID)
QPointer<DLSafeArea> androidSafeArea;

qreal activeDevicePixelRatio()
{
    if (QWindow* window = QGuiApplication::focusWindow()) {
        return window->devicePixelRatio();
    }
    if (QScreen* screen = QGuiApplication::primaryScreen()) {
        return screen->devicePixelRatio();
    }
    return 1.0;
}

void requestAndroidInsets()
{
    QNativeInterface::QAndroidApplication::runOnAndroidMainThread([] {
        QJniObject::callStaticMethod<void>(
            "com/delearner/app/DLQtActivity",
            "requestSafeAreaInsets",
            "()V");
    });
}
#endif
}

DLSafeArea::DLSafeArea(QObject* parent)
    : QObject(parent)
{
#if defined(Q_OS_ANDROID)
    androidSafeArea = this;
    requestAndroidInsets();
#elif defined(Q_OS_IOS)
    DLInstallIosSafeAreaObserver(this);
#endif
}

qreal DLSafeArea::top() const
{
    return m_top;
}

qreal DLSafeArea::right() const
{
    return m_right;
}

qreal DLSafeArea::bottom() const
{
    return m_bottom;
}

qreal DLSafeArea::left() const
{
    return m_left;
}

void DLSafeArea::setInsets(qreal top, qreal right, qreal bottom, qreal left)
{
    top = normalizedInset(top);
    right = normalizedInset(right);
    bottom = normalizedInset(bottom);
    left = normalizedInset(left);

    if (qFuzzyCompare(m_top, top)
        && qFuzzyCompare(m_right, right)
        && qFuzzyCompare(m_bottom, bottom)
        && qFuzzyCompare(m_left, left)) {
        return;
    }

    m_top = top;
    m_right = right;
    m_bottom = bottom;
    m_left = left;
    emit insetsChanged();
}

void DLSafeArea::setInsetsFromPixels(int top, int right, int bottom, int left,
                                    qreal devicePixelRatio)
{
    const qreal scale = devicePixelRatio > 0.0 ? devicePixelRatio : 1.0;
    setInsets(top / scale, right / scale, bottom / scale, left / scale);
}

#if defined(Q_OS_ANDROID)
extern "C" JNIEXPORT void JNICALL
Java_com_delearner_app_DLQtActivity_updateSafeAreaInsets(
    JNIEnv*, jclass, jint top, jint right, jint bottom, jint left)
{
    const QPointer<DLSafeArea> safeArea = androidSafeArea;
    if (!safeArea) {
        return;
    }

    QMetaObject::invokeMethod(safeArea, [safeArea, top, right, bottom, left] {
        if (safeArea) {
            safeArea->setInsetsFromPixels(top, right, bottom, left,
                                          activeDevicePixelRatio());
        }
    }, Qt::QueuedConnection);
}
#endif

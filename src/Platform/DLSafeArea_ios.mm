#include "DLSafeArea.h"

#include <QDebug>
#include <QMetaObject>
#include <QPointer>

#import <UIKit/UIKit.h>

namespace {
QPointer<DLSafeArea> iosSafeArea;

UIWindow* activeWindow()
{
    for (UIScene* scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class]
            || scene.activationState == UISceneActivationStateUnattached) {
            continue;
        }

        UIWindowScene* windowScene = (UIWindowScene*)scene;
        for (UIWindow* window in windowScene.windows) {
            if (window.isKeyWindow) {
                return window;
            }
        }
        if (windowScene.windows.count > 0) {
            return windowScene.windows.firstObject;
        }
    }
    return nil;
}

void updateIosSafeArea()
{
    dispatch_async(dispatch_get_main_queue(), ^{
        const QPointer<DLSafeArea> safeArea = iosSafeArea;
        UIWindow* window = activeWindow();
        if (!safeArea || !window) {
            return;
        }

        const UIEdgeInsets insets = window.safeAreaInsets;
        qInfo().nospace() << "iOS safe area points top=" << insets.top
                          << " right=" << insets.right
                          << " bottom=" << insets.bottom
                          << " left=" << insets.left;
        QMetaObject::invokeMethod(safeArea, [safeArea, insets] {
            if (safeArea) {
                // UIKit safe-area values are already expressed in logical points.
                safeArea->setInsets(insets.top, insets.right,
                                    insets.bottom, insets.left);
            }
        }, Qt::QueuedConnection);
    });
}
}

@interface DLSafeAreaNotificationObserver : NSObject
@end

@implementation DLSafeAreaNotificationObserver

- (void)requestUpdate:(NSNotification*)notification
{
    Q_UNUSED(notification);
    updateIosSafeArea();
    // Rotation/layout notifications may arrive before UIKit applies final insets.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 100 * NSEC_PER_MSEC),
                   dispatch_get_main_queue(), ^{ updateIosSafeArea(); });
}

@end

void DLInstallIosSafeAreaObserver(DLSafeArea* safeArea)
{
    iosSafeArea = safeArea;

    static DLSafeAreaNotificationObserver* observer = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        observer = [[DLSafeAreaNotificationObserver alloc] init];
        NSNotificationCenter* center = NSNotificationCenter.defaultCenter;
        [center addObserver:observer
                   selector:@selector(requestUpdate:)
                       name:UIApplicationDidBecomeActiveNotification
                     object:nil];
        [center addObserver:observer
                   selector:@selector(requestUpdate:)
                       name:UIWindowDidBecomeKeyNotification
                     object:nil];
        [center addObserver:observer
                   selector:@selector(requestUpdate:)
                       name:UIWindowDidBecomeVisibleNotification
                     object:nil];
        [center addObserver:observer
                   selector:@selector(requestUpdate:)
                       name:UIDeviceOrientationDidChangeNotification
                     object:nil];
        [UIDevice.currentDevice beginGeneratingDeviceOrientationNotifications];
    });

    [observer requestUpdate:nil];
}

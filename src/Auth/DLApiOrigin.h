#pragma once

#include <QNetworkRequest>
#include <QUrl>

namespace DLApiOrigin {
QUrl configured();
QNetworkRequest request(const QUrl& origin, const QString& route);
}

#include "DLApiOrigin.h"

#include <QHostAddress>

namespace {
bool isOrigin(const QUrl& url)
{
    return url.isValid() && !url.host().isEmpty() && url.userInfo().isEmpty()
        && !url.authority().contains('@') && !url.hasQuery() && !url.hasFragment()
        && (url.path().isEmpty() || url.path() == "/");
}
}

QUrl DLApiOrigin::configured()
{
    const QUrl approved(QStringLiteral(DELEARNER_APPROVED_API_ORIGIN), QUrl::StrictMode);
    if (!qEnvironmentVariableIsSet("DELEARNER_API_BASE_URL"))
        return approved;

    const QUrl candidate(qEnvironmentVariable("DELEARNER_API_BASE_URL"), QUrl::StrictMode);
    if (!isOrigin(candidate))
        return {};
#ifdef DELEARNER_DEBUG_ORIGIN
    if (candidate.scheme() == "http" && QHostAddress(candidate.host()).isLoopback())
        return candidate;
#endif
    if (candidate.scheme() == "https" && candidate.host() == approved.host()
        && candidate.port(443) == approved.port(443))
        return approved;
    return {};
}

QNetworkRequest DLApiOrigin::request(const QUrl& origin, const QString& route)
{
    const QUrl relative(route, QUrl::StrictMode);
    const bool localHttp = origin.scheme() == "http" && QHostAddress(origin.host()).isLoopback();
    if ((!localHttp && origin.scheme() != "https") || !isOrigin(origin) || !relative.isRelative() || !relative.authority().isEmpty()
        || !route.startsWith('/') || route.startsWith("//"))
        return {};

    QNetworkRequest request(origin.resolved(relative));
    request.setAttribute(QNetworkRequest::RedirectPolicyAttribute, QNetworkRequest::SameOriginRedirectPolicy);
    return request;
}

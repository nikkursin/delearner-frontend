#include "DLCredentialVault.h"

#include <QJniObject>
#include <QCoreApplication>

namespace {
constexpr char vault[] = "com/delearner/app/DLCredentialVault";
}

bool DLCredentialVault::store(const QString& id, const QString& token)
{
    return QJniObject::callStaticMethod<jboolean>(vault, "store",
        "(Landroid/content/Context;Ljava/lang/String;Ljava/lang/String;)Z",
        QNativeInterface::QAndroidApplication::context().object(),
        QJniObject::fromString(id).object(), QJniObject::fromString(token).object());
}

QString DLCredentialVault::read(const QString& id)
{
    return QJniObject::callStaticObjectMethod(vault, "read",
        "(Landroid/content/Context;Ljava/lang/String;)Ljava/lang/String;",
        QNativeInterface::QAndroidApplication::context().object(),
        QJniObject::fromString(id).object()).toString();
}

bool DLCredentialVault::remove(const QString& id)
{
    return QJniObject::callStaticMethod<jboolean>(vault, "remove",
        "(Landroid/content/Context;Ljava/lang/String;)Z",
        QNativeInterface::QAndroidApplication::context().object(),
        QJniObject::fromString(id).object());
}

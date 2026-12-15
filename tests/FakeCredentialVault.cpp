#include "Auth/DLCredentialVault.h"

#include <QHash>

namespace {
QHash<QString, QString> items;
bool available = true;
}

void setTestVaultAvailable(bool value)
{
    available = value;
}

bool DLCredentialVault::store(const QString& id, const QString& token)
{
    if (!available)
        return false;
    items.insert(id, token);
    return true;
}

QString DLCredentialVault::read(const QString& id)
{
    return available ? items.value(id) : QString();
}

bool DLCredentialVault::remove(const QString& id)
{
    if (!available)
        return false;
    items.remove(id);
    return true;
}

#pragma once

#include <QString>

// Keys are scoped to one local profile and owner. An empty read means the
// caller could not retrieve a usable online credential.
namespace DLCredentialVault {
bool store(const QString& id, const QString& token);
QString read(const QString& id);
bool remove(const QString& id);
}

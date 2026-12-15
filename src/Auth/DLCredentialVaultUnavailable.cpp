#include "DLCredentialVault.h"

// The supported desktop and mobile kits provide native implementations.
bool DLCredentialVault::store(const QString&, const QString&) { return false; }
QString DLCredentialVault::read(const QString&) { return {}; }
bool DLCredentialVault::remove(const QString&) { return false; }

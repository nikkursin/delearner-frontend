#ifndef DLREGISTRATIONVALIDATOR_H
#define DLREGISTRATIONVALIDATOR_H

#include <QString>
#include <QVariantMap>

class DLRegistrationValidator
{
public:
    static QVariantMap validate(const QString& displayName,
                                const QString& email,
                                const QString& password,
                                const QString& repeatPassword);
    static QString displayNameError(const QString& displayName);
    static QString emailError(const QString& email);
    static QString passwordError(const QString& password);
};

#endif // DLREGISTRATIONVALIDATOR_H

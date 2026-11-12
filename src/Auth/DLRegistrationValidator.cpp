#include "DLRegistrationValidator.h"

#include <QChar>
#include <QStringList>

namespace {
qsizetype unicodeCharacterCount(const QString& value)
{
    return value.toUcs4().size();
}

bool containsControlCharacter(const QString& value)
{
    for (const char32_t character : value.toUcs4()) {
        if (QChar::category(character) == QChar::Other_Control) {
            return true;
        }
    }
    return false;
}

bool containsWhitespace(const QString& value)
{
    for (const char32_t character : value.toUcs4()) {
        if (QChar::isSpace(character)) {
            return true;
        }
    }
    return false;
}

bool isAllWhitespace(const QString& value)
{
    if (value.isEmpty()) {
        return false;
    }
    for (const char32_t character : value.toUcs4()) {
        if (!QChar::isSpace(character)) {
            return false;
        }
    }
    return true;
}

bool isValidDomainLabel(const QString& label)
{
    if (label.isEmpty() || label.startsWith(QLatin1Char('-')) || label.endsWith(QLatin1Char('-'))) {
        return false;
    }
    for (const char32_t character : label.toUcs4()) {
        if (!QChar::isLetterOrNumber(character) && character != U'-') {
            return false;
        }
    }
    return true;
}
}

QVariantMap DLRegistrationValidator::validate(const QString& displayName,
                                              const QString& email,
                                              const QString& password,
                                              const QString& repeatPassword)
{
    QVariantMap errors;
    if (const QString error = displayNameError(displayName); !error.isEmpty()) {
        errors.insert(QStringLiteral("displayName"), error);
    }
    if (const QString error = emailError(email); !error.isEmpty()) {
        errors.insert(QStringLiteral("email"), error);
    }
    if (const QString error = passwordError(password); !error.isEmpty()) {
        errors.insert(QStringLiteral("password"), error);
    }
    if (repeatPassword.isEmpty()) {
        errors.insert(QStringLiteral("repeatPassword"), QStringLiteral("Repeat your password."));
    } else if (password != repeatPassword) {
        errors.insert(QStringLiteral("repeatPassword"), QStringLiteral("Passwords do not match."));
    }
    return errors;
}

QString DLRegistrationValidator::displayNameError(const QString& displayName)
{
    const QString trimmed = displayName.trimmed();
    const qsizetype length = unicodeCharacterCount(trimmed);
    if (length < 2 || length > 80 || containsControlCharacter(trimmed)) {
        return QStringLiteral("Enter a name between 2 and 80 characters.");
    }
    return {};
}

QString DLRegistrationValidator::emailError(const QString& email)
{
    const QString normalizedEmail = email.trimmed().toCaseFolded();
    const qsizetype length = unicodeCharacterCount(normalizedEmail);
    if (length < 3 || length > 254 || containsWhitespace(normalizedEmail)
        || containsControlCharacter(normalizedEmail)
        || normalizedEmail.count(QLatin1Char('@')) != 1) {
        return QStringLiteral("Enter a valid email address.");
    }

    const qsizetype separator = normalizedEmail.indexOf(QLatin1Char('@'));
    const QString localPart = normalizedEmail.left(separator);
    const QString domain = normalizedEmail.mid(separator + 1);
    if (localPart.isEmpty() || domain.isEmpty()) {
        return QStringLiteral("Enter a valid email address.");
    }

    const QStringList labels = domain.split(QLatin1Char('.'), Qt::KeepEmptyParts);
    if (labels.size() < 2) {
        return QStringLiteral("Enter a valid email address.");
    }
    for (const QString& label : labels) {
        if (!isValidDomainLabel(label)) {
            return QStringLiteral("Enter a valid email address.");
        }
    }
    return {};
}

QString DLRegistrationValidator::passwordError(const QString& password)
{
    const auto characters = password.toUcs4();
    const qsizetype length = characters.size();
    if (length < 8 || length > 128 || isAllWhitespace(password)) {
        return QStringLiteral("Use 8 to 128 characters; shorter passwords need two character types.");
    }
    if (length >= 12) {
        return {};
    }

    bool hasLower = false;
    bool hasUpper = false;
    bool hasDigit = false;
    bool hasNonAlphanumeric = false;
    for (const char32_t character : characters) {
        hasLower = hasLower || QChar::isLower(character);
        hasUpper = hasUpper || QChar::isUpper(character);
        hasDigit = hasDigit || QChar::isDigit(character);
        hasNonAlphanumeric = hasNonAlphanumeric || !QChar::isLetterOrNumber(character);
    }
    const int characterClasses = static_cast<int>(hasLower) + static_cast<int>(hasUpper)
        + static_cast<int>(hasDigit) + static_cast<int>(hasNonAlphanumeric);
    return characterClasses >= 2
        ? QString()
        : QStringLiteral("Use 8 to 128 characters; shorter passwords need two character types.");
}

#ifndef DLQUIZRESULT_H
#define DLQUIZRESULT_H

#include <QString>

struct DLQuizResult
{
    static QString tierForAccuracy(int accuracy)
    {
        if (accuracy <= 40) {
            return QStringLiteral("practice");
        }
        if (accuracy <= 80) {
            return QStringLiteral("good");
        }
        return QStringLiteral("excellent");
    }

    QString quizType;
    QString quizTitle;
    int total = 0;
    int answered = 0;
    int correct = 0;
    int wrong = 0;
    int accuracy = 0;
    QString scoreTier;
    QString groupId;
};

#endif // DLQUIZRESULT_H

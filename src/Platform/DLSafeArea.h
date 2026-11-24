#pragma once

#include <QObject>

class DLSafeArea final : public QObject
{
    Q_OBJECT
    Q_PROPERTY(qreal top READ top NOTIFY insetsChanged)
    Q_PROPERTY(qreal right READ right NOTIFY insetsChanged)
    Q_PROPERTY(qreal bottom READ bottom NOTIFY insetsChanged)
    Q_PROPERTY(qreal left READ left NOTIFY insetsChanged)

public:
    explicit DLSafeArea(QObject* parent = nullptr);

    qreal top() const;
    qreal right() const;
    qreal bottom() const;
    qreal left() const;

    void setInsets(qreal top, qreal right, qreal bottom, qreal left);
    void setInsetsFromPixels(int top, int right, int bottom, int left,
                             qreal devicePixelRatio);

signals:
    void insetsChanged();

private:
    qreal m_top = 0.0;
    qreal m_right = 0.0;
    qreal m_bottom = 0.0;
    qreal m_left = 0.0;
};

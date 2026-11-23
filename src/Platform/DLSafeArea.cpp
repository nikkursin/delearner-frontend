#include "DLSafeArea.h"

#include <QtGlobal>

namespace {
qreal normalizedInset(qreal inset)
{
    return qMax(qreal(0.0), inset);
}
}

DLSafeArea::DLSafeArea(QObject* parent)
    : QObject(parent)
{
}

qreal DLSafeArea::top() const
{
    return m_top;
}

qreal DLSafeArea::right() const
{
    return m_right;
}

qreal DLSafeArea::bottom() const
{
    return m_bottom;
}

qreal DLSafeArea::left() const
{
    return m_left;
}

void DLSafeArea::setInsets(qreal top, qreal right, qreal bottom, qreal left)
{
    top = normalizedInset(top);
    right = normalizedInset(right);
    bottom = normalizedInset(bottom);
    left = normalizedInset(left);

    if (qFuzzyCompare(m_top, top)
        && qFuzzyCompare(m_right, right)
        && qFuzzyCompare(m_bottom, bottom)
        && qFuzzyCompare(m_left, left)) {
        return;
    }

    m_top = top;
    m_right = right;
    m_bottom = bottom;
    m_left = left;
    emit insetsChanged();
}

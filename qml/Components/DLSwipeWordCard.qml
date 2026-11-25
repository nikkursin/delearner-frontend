import QtQuick.Controls

SwipeDelegate {
    required property real cornerRadius

    // The rounded content is the card surface. Platform styles can supply
    // side padding and a rectangular background independently of padding.
    padding: 0
    leftPadding: 0
    rightPadding: 0
    background: null
    clip: true
}

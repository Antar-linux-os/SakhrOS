// The first thing a person sees after the boot menu: our flat palette tone, the palm mark and صخر, rather than
// Plasma's own splash with KDE's logo and the words "بلازما من كدي" (measured on the 6c81ff4 boot).
import QtQuick 2.15

Item {
    id: root
    width: 1280
    height: 800

    Rectangle {
        anchors.fill: parent
        color: "#1b1d20"
    }

    Column {
        anchors.centerIn: parent
        spacing: 24

        Image {
            anchors.horizontalCenter: parent.horizontalCenter
            source: "palm.png"
            sourceSize.width: 192
            sourceSize.height: 192
            fillMode: Image.PreserveAspectFit
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "صخر"
            color: "#f7f8f9"
            font.pixelSize: 56
            font.weight: Font.DemiBold
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "نظام التشغيل"
            color: "#a8adb3"
            font.pixelSize: 22
        }
    }
}

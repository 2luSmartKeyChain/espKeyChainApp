pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs

ApplicationWindow {
    id: root
    width: 390
    height: 820
    visible: true
    title: "2lu Keychain"
    color: Theme.bg

    // Top Header Bar
    header: ToolBar {
        height: 52
        background: Rectangle {
            color: Theme.surface
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 1
                color: Theme.border
            }
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 16

            Label {
                text: "2lu Keychain"
                font.pixelSize: 17
                font.bold: true
                color: Theme.textPrimary
                Layout.fillWidth: true
            }

            // Quick Theme Switcher Pill (Cycles System -> Light -> Dark)
            Rectangle {
                implicitWidth: modeRow.implicitWidth + 18
                implicitHeight: 28
                radius: 14
                color: Theme.accentSubtle
                border.color: Theme.border
                border.width: 1

                RowLayout {
                    id: modeRow
                    anchors.centerIn: parent
                    spacing: 5
                    Label {
                        text: Theme.isDark ? "☾" : "☀"
                        font.pixelSize: 12
                        color: Theme.accent
                    }
                    Label {
                        text: Theme.modeLabel
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.accent
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: Theme.cycleMode()
                }
            }
        }
    }

    // Main Swipeable Content Area (4 Blank Pages)
    SwipeView {
        id: swipeView
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: navBar.top
        currentIndex: navBar.currentIndex

        // Page 0: Home
        // Item {
        //     Rectangle {
        //         anchors.fill: parent
        //         color: Theme.bg
        //         Label {
        //             anchors.centerIn: parent
        //             text: "Home"
        //             color: Theme.textMuted
        //             font.pixelSize: 16
        //         }
        //     }
        // }
        HomePage{
            id: homePage
        }

        // Page 1: Studio
        StudioPage{
            id: studioPage
        }

        // Page 2: Finder
        FinderPage{
            id: finderPage
        }

        // Page 3: Sync & OTA
        SyncOtaPage{
            id: syncOtaPage
        }
    }

    // Bottom Navigation Bar
    TabBar {
        id: navBar
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 64
        currentIndex: swipeView.currentIndex

        background: Rectangle {
            color: Theme.surface
            Rectangle {
                anchors.top: parent.top
                width: parent.width
                height: 1
                color: Theme.border
            }
        }

        Repeater {
            model: [
                { label: "Home",       glyph: "⌂" },
                { label: "Studio",     glyph: "✦" },
                { label: "Finder",     glyph: "◎" },
                { label: "Sync & OTA", glyph: "⇅" }
            ]

            TabButton {
                id: tabBtn

                required property var modelData

                readonly property bool isSelected: TabBar.index === navBar.currentIndex

                background: Item {
                    // Subtle top active pill indicator
                    Rectangle {
                        anchors.top: parent.top
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 28
                        height: 3
                        radius: 2
                        color: Theme.accent
                        visible: tabBtn.isSelected
                    }
                }

                contentItem: ColumnLayout {
                    spacing: 3
                    Label {
                        Layout.alignment: Qt.AlignHCenter
                        text: tabBtn.modelData.glyph
                        font.pixelSize: 18
                        color: tabBtn.isSelected ? Theme.accent : Theme.textMuted
                    }
                    Label {
                        Layout.alignment: Qt.AlignHCenter
                        text: tabBtn.modelData.label
                        font.pixelSize: 11
                        font.bold: tabBtn.isSelected
                        color: tabBtn.isSelected ? Theme.accent : Theme.textMuted
                    }
                }
            }
        }
    }

    FolderDialog {
        id: backupFolderDialog
        title: "Select or Create 2luKeychain Folder in Downloads"
        onAccepted: StorageManager.setBackupFolder(selectedFolder)
    }

    Popup {
        anchors.centerIn: Overlay.overlay
        width: Math.min(330, root.width - 32)
        visible: !StorageManager.hasValidFolder
        modal: true
        closePolicy: Popup.NoAutoClose
        padding: 18

        background: Rectangle {
            radius: 14
            color: Theme.surface
            border.color: Theme.border
            border.width: 1
        }

        ColumnLayout {
            width: parent.width
            spacing: 12

            Label {
                text: "Select Storage Folder"
                font.pixelSize: 15; font.bold: true
                color: Theme.textPrimary
            }
            Label {
                text: "Choose a folder inside Downloads to store your .kgif files, order.txt, default.txt, and manifest.json."
                font.pixelSize: 12
                color: Theme.textSecondary
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }
            Rectangle {
                Layout.fillWidth: true
                height: 42; radius: 8
                color: Theme.accent
                Label {
                    anchors.centerIn: parent
                    text: "📂 Choose Folder"
                    font.pixelSize: 13; font.bold: true
                    color: Theme.accentText
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: backupFolderDialog.open()
                }
            }
        }
    }
}

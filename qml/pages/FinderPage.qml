pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtPositioning
import QtLocation

Flickable {
    id: root
    contentWidth: width
    contentHeight: mainCol.implicitHeight + 32
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    // Mock Last-Seen GPS & Live RSSI State (Later bound to C++ BleClient)
    property double lastLat: BleClient.lastLat
    property double lastLng: BleClient.lastLng
    property string lastLocName: "N/A"
    property int uncertaintyMeters: BleClient.uncertaintyMeters
    property string lastSeenTime: BleClient.lastSeenTime

    property bool inRange: BleClient.isConnected
    property int liveRssi: BleClient.smoothedRssi
    property bool isRinging: false

    ColumnLayout {
        id: mainCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 16
        spacing: 14

        Label {
            text: "LAST KNOWN LOCATION"
            font.pixelSize: 11
            font.bold: true
            color: Theme.textSecondary
            Layout.leftMargin: 4
        }

        // Adaptive GPS Mode Badge (30s Eco vs 2s High-Accuracy)
        Label {
            visible: BleClient.isConnected
            text: BleClient.highAccuracyGps ? "GPS: 2s High-Acc" : "GPS: 30s Eco"
            font.pixelSize: 10
            font.bold: true
            font.family: "Monospace"
            color: BleClient.highAccuracyGps ? Theme.warning : Theme.success
        }

        // CARD 1: LAST-SEEN GPS PIN & UNCERTAINTY RADIUS
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: mapCol.implicitHeight + 24
            radius: 12
            color: Theme.surface
            border.color: Theme.border
            border.width: 1

            ColumnLayout {
                id: mapCol
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10

                // Stylized Vector Map & Radius Canvas
                // Rectangle {
                //     Layout.fillWidth: true
                //     height: 190
                //     radius: 10
                //     color: Theme.bg
                //     border.color: Theme.border
                //     border.width: 1
                //     clip: true

                //     Canvas {
                //         id: mapCanvas
                //         anchors.fill: parent
                //         onPaint: {
                //             var ctx = getContext("2d")
                //             ctx.clearRect(0, 0, width, height)

                //             // Subtle coordinate grid lines
                //             ctx.strokeStyle = Theme.isDark ? "#1E242D" : "#E2E8F0"
                //             ctx.lineWidth = 1
                //             for (var x = 24; x < width; x += 32) {
                //                 ctx.beginPath(); ctx.moveTo(x, 0); ctx.lineTo(x, height); ctx.stroke()
                //             }
                //             for (var y = 24; y < height; y += 32) {
                //                 ctx.beginPath(); ctx.moveTo(0, y); ctx.lineTo(width, y); ctx.stroke()
                //             }

                //             // Stylized road lines
                //             ctx.strokeStyle = Theme.isDark ? "#2A323E" : "#CBD5E1"
                //             ctx.lineWidth = 4
                //             ctx.beginPath()
                //             ctx.moveTo(0, height * 0.65)
                //             ctx.quadraticCurveTo(width * 0.45, height * 0.45, width, height * 0.25)
                //             ctx.stroke()

                //             ctx.beginPath()
                //             ctx.moveTo(width * 0.35, 0)
                //             ctx.lineTo(width * 0.62, height)
                //             ctx.stroke()
                //         }

                //         Connections {
                //             target: Theme
                //             function onIsDarkChanged() { mapCanvas.requestPaint() }
                //         }
                //     }

                //     // Translucent Uncertainty Radius Circle
                //     Rectangle {
                //         anchors.centerIn: parent
                //         width: Math.min(150, Math.max(46, root.uncertaintyMeters * 4))
                //         height: width
                //         radius: width / 2
                //         color: Qt.rgba(0.0, 0.89, 1.0, 0.14)
                //         border.color: Theme.accent
                //         border.width: 1.5
                //     }

                //     // Center GPS Pin Marker
                //     Rectangle {
                //         anchors.centerIn: parent
                //         width: 16; height: 16; radius: 8
                //         color: Theme.accent
                //         border.color: Theme.surface
                //         border.width: 3
                //     }

                //     // Radius Badge (Top-Right)
                //     Rectangle {
                //         anchors.top: parent.top
                //         anchors.right: parent.right
                //         anchors.margins: 8
                //         implicitWidth: radLbl.implicitWidth + 14
                //         implicitHeight: 22
                //         radius: 11
                //         color: Theme.surface
                //         border.color: Theme.border; border.width: 1

                //         Label {
                //             id: radLbl
                //             anchors.centerIn: parent
                //             text: "~" + root.uncertaintyMeters + "m radius"
                //             font.pixelSize: 10; font.bold: true; font.family: "Monospace"
                //             color: Theme.accent
                //         }
                //     }

                //     // Lat/Lng Pill (Bottom-Left)
                //     Rectangle {
                //         anchors.bottom: parent.bottom
                //         anchors.left: parent.left
                //         anchors.margins: 8
                //         implicitWidth: coordLbl.implicitWidth + 14
                //         implicitHeight: 22
                //         radius: 6
                //         color: Theme.surface
                //         border.color: Theme.border; border.width: 1

                //         Label {
                //             id: coordLbl
                //             anchors.centerIn: parent
                //             text: root.lastLat.toFixed(4) + "°N, " + root.lastLng.toFixed(4) + "°E"
                //             font.pixelSize: 10; font.family: "Monospace"
                //             color: Theme.textSecondary
                //         }
                //     }
                // }

                // Embedded Interactive Map + "Open in Google Maps" Button
                Rectangle {
                    Layout.fillWidth: true
                    height: 220
                    radius: 10
                    color: Theme.bg
                    border.color: Theme.border
                    border.width: 1
                    clip: true

                    Plugin{
                        id: osmPlugin
                        name: "osm"
                    }

                    Map {
                        id: finderMap
                        anchors.fill: parent
                        plugin: osmPlugin

                        readonly property geoCoordinate targetCoord: QtPositioning.coordinate(root.lastLat, root.lastLng)

                        center: targetCoord
                        zoomLevel: 17

                        activeMapType: supportedMapTypes.find(t => t.style === MapType.CustomMap)
                                       ?? supportedMapTypes[supportedMapTypes.length - 1]
                                       ?? activeMapType

                        GeocodeModel{
                            plugin: osmPlugin
                            query: finderMap.targetCoord
                            autoUpdate: true

                            onLocationsChanged: {
                                if (count > 0) {
                                    let addr = get(0).address
                                    // Pick the best available detail (street/district/city) or full text
                                    root.lastLocName = addr.text || [addr.street, addr.district, addr.city].filter(Boolean).join(", ")
                                }
                            }
                        }

                        MapCircle {
                            center: finderMap.targetCoord
                            radius: root.uncertaintyMeters
                            color: Qt.rgba(0.0, 0.89, 1.0, 0.18)
                            border.color: Theme.accent
                            border.width: 2
                        }

                        MapQuickItem {
                            coordinate: finderMap.targetCoord
                            anchorPoint: Qt.point(pinDot.width / 2, pinDot.height / 2)

                            sourceItem: Rectangle {
                                id: pinDot
                                width: 18
                                height: 18
                                radius: 9
                                color: Theme.accent
                                border.color: "#FFFFFF"
                                border.width: 3
                            }
                        }

                        PinchHandler {
                            id: pinch
                            target: null
                            property geoCoordinate startCentroid
                            onActiveChanged: if (active) startCentroid = finderMap.toCoordinate(pinch.centroid.position, false)
                            onScaleChanged: (delta) => {
                                finderMap.zoomLevel += Math.log2(delta)
                                finderMap.alignCoordinateToPoint(startCentroid, pinch.centroid.position)
                            }
                        }

                        DragHandler {
                            target: null
                            onTranslationChanged: (delta) => finderMap.pan(-delta.x, -delta.y)
                        }

                        WheelHandler {
                            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                            rotationScale: 1 / 120
                            property: "zoomLevel"
                        }
                    }





                    // Top-Right Radius Badge
                    Rectangle {
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: 8
                        implicitWidth: radLbl.implicitWidth + 14
                        implicitHeight: 22
                        radius: 11
                        color: Theme.surface
                        border.color: Theme.border; border.width: 1

                        Label {
                            id: radLbl
                            anchors.centerIn: parent
                            text: "~" + root.uncertaintyMeters + "m radius"
                            font.pixelSize: 10; font.bold: true; font.family: "Monospace"
                            color: Theme.accent
                        }
                    }

                    // Bottom-Left "Open in Google Maps" Pill Button
                    Rectangle {
                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        anchors.margins: 8
                        implicitWidth: gmapLbl.implicitWidth + 16
                        implicitHeight: 28
                        radius: 14
                        color: Theme.surface
                        border.color: Theme.accent; border.width: 1

                        Label {
                            id: gmapLbl
                            anchors.centerIn: parent
                            text: "🗺 Open in Google Maps"
                            font.pixelSize: 11; font.bold: true
                            color: Theme.accent
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                var query = root.lastLat + "," + root.lastLng
                                Qt.openUrlExternally("geo:" + query + "?q=" + query + "(2lu+Keychain)")
                            }
                        }
                    }

                    // Bottom-Right Re-Center Pin Button
                    Rectangle {
                        anchors.bottom: parent.bottom
                        anchors.right: parent.right
                        anchors.margins: 8
                        width: 28; height: 28; radius: 14
                        color: Theme.surface
                        border.color: Theme.border; border.width: 1

                        Label {
                            anchors.centerIn: parent
                            text: "⌖"
                            font.pixelSize: 14; font.bold: true
                            color: Theme.accent
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                finderMap.center = QtPositioning.coordinate(root.lastLat, root.lastLng)
                                finderMap.zoomLevel = 17
                            }
                        }
                    }
                }



                // Location Address & Timestamp Row
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Label {
                            text: root.lastLocName
                            font.pixelSize: 13; font.bold: true
                            color: Theme.textPrimary
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        Label {
                            text: "Disconnected: " + root.lastSeenTime
                            font.pixelSize: 11
                            color: Theme.textMuted
                        }
                    }

                    // Simulate Weak-RSSI Pin Drop Button (for testing)
                    Rectangle {
                        implicitWidth: 96
                        height: 32; radius: 8
                        color: Theme.bg
                        border.color: Theme.border; border.width: 1
                        Label {
                            anchors.centerIn: parent
                            text: "📍 Drop Pin"
                            font.pixelSize: 11; font.bold: true
                            color: Theme.textPrimary
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                // root.uncertaintyMeters = Math.floor(8 + Math.random() * 22)
                                // root.lastSeenTime = "Just now (RSSI -85 dBm)"
                                BleClient.dropManualPin()
                                mapCanvas.requestPaint()
                            }
                        }
                    }
                }
            }
        }

        // CARD 2: CLOSE-RANGE HOT / COLD PROXIMITY RADAR
        Label {
            text: "CLOSE-RANGE RADAR"
            font.pixelSize: 11
            font.bold: true
            color: Theme.textSecondary
            Layout.leftMargin: 4
        }

        Rectangle {
            id: radarCard
            Layout.fillWidth: true
            implicitHeight: radarCol.implicitHeight + 24
            radius: 12
            color: Theme.surface
            border.color: Theme.border
            border.width: 1

            readonly property real proximityRatio: Math.max(0.05, Math.min(1.0, (root.liveRssi + 95) / 50.0))
            readonly property string heatLabel: {
                if (!root.inRange) return "OUT OF RANGE"
                if (root.liveRssi >= -58) return "VERY HOT • ~1m"
                if (root.liveRssi >= -72) return "WARM • ~4m"
                return "COLD • ~10m+"
            }
            readonly property color heatColor: {
                if (!root.inRange) return Theme.textMuted
                if (root.liveRssi >= -58) return Theme.success
                if (root.liveRssi >= -72) return Theme.warning
                return Theme.accent
            }

            ColumnLayout {
                id: radarCol
                anchors.fill: parent
                anchors.margins: 12
                spacing: 12

                // Top Signal Status & Heat Label
                RowLayout {
                    Layout.fillWidth: true

                    Label {
                        text: root.inRange ? ("Signal: " + BleClient.signalPercent + "% (" + root.liveRssi + " dBm)") : "Signal Lost"
                        font.pixelSize: 13; font.bold: true; font.family: "Monospace"
                        color: Theme.textPrimary
                        Layout.fillWidth: true
                    }

                    Rectangle {
                        implicitWidth: heatLbl.implicitWidth + 14
                        implicitHeight: 24
                        radius: 12
                        color: Theme.bg
                        border.color: radarCard.heatColor
                        border.width: 1

                        Label {
                            id: heatLbl
                            anchors.centerIn: parent
                            text: radarCard.heatLabel
                            font.pixelSize: 10; font.bold: true; font.family: "Monospace"
                            color: radarCard.heatColor
                        }
                    }
                }

                // Visual Proximity Meter Bar
                Rectangle {
                    Layout.fillWidth: true
                    height: 12
                    radius: 6
                    color: Theme.bg
                    border.color: Theme.border
                    border.width: 1

                    Rectangle {
                        width: root.inRange ? (parent.width * radarCard.proximityRatio) : 0
                        height: parent.height
                        radius: 6
                        color: radarCard.heatColor
                        Behavior on width { NumberAnimation { duration: 200 } }
                    }
                }

                // // Desktop Test Simulator Slider (Drag to preview Cold -> Warm -> Very Hot)
                // RowLayout {
                //     Layout.fillWidth: true
                //     spacing: 8

                //     Label {
                //         text: "Test RSSI:"
                //         font.pixelSize: 11
                //         color: Theme.textMuted
                //     }

                //     Slider {
                //         id: rssiSimSlider
                //         Layout.fillWidth: true
                //         from: -95
                //         to: -45
                //         stepSize: 1
                //         value: root.liveRssi
                //         onMoved: {
                //             root.inRange = true
                //             root.liveRssi = value
                //         }
                //     }
                // }

                // Ring Keychain Now Button
                Rectangle {
                    Layout.fillWidth: true
                    height: 44
                    radius: 10
                    opacity: root.inRange ? 1.0 : 0.45
                    color: root.isRinging ? Theme.warning : Theme.accent
                    border.color: root.isRinging ? Theme.warning : Theme.accent
                    border.width: 1

                    Label {
                        anchors.centerIn: parent
                        text: root.isRinging ? "🔕 Stop Ringing Keychain" : "🔔 Ring Keychain Now"
                        font.pixelSize: 13
                        font.bold: true
                        color: root.isRinging ? "#0D0F12" : Theme.accentText
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: root.inRange
                        onClicked: {
                            root.isRinging = !root.isRinging
                            BleClient.post(root.isRinging ? "/alarm/esp:1" : "/alarm/esp:0")
                        }
                    }
                }
            }
        }

    }
}

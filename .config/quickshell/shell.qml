import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io

ShellRoot {
    PanelWindow {
        id: bar
        anchors {
            top: true
            left: true
            right: true
        }

        implicitHeight: 30
        color: mocha.base
        exclusionMode: ExclusionMode.Auto

        // Official Catppuccin Mocha Palette
        QtObject {
            id: mocha
            readonly property color rosewater: "#f5e0dc"
            readonly property color flamingo:  "#f2cdcd"
            readonly property color pink:      "#f5c2e7"
            readonly property color mauve:     "#cba6f7"
            readonly property color red:       "#f38ba8"
            readonly property color maroon:    "#eba0ac"
            readonly property color peach:     "#fab387"
            readonly property color yellow:    "#f9e2af"
            readonly property color green:     "#a6e3a1"
            readonly property color teal:      "#94e2d5"
            readonly property color sky:       "#89dceb"
            readonly property color sapphire:  "#74c7ec"
            readonly property color blue:      "#89b4fa"
            readonly property color lavender:  "#b4befe"
            readonly property color text:      "#cdd6f4"
            readonly property color subtext1:  "#bac2de"
            readonly property color subtext0:  "#a6adc8"
            readonly property color overlay2:  "#9399b2"
            readonly property color overlay1:  "#7f849c"
            readonly property color overlay0:  "#6c7086"
            readonly property color surface2:  "#585b70"
            readonly property color surface1:  "#45475a"
            readonly property color surface0:  "#313244"
            readonly property color base:      "#1e1e2e"
            readonly property color mantle:    "#181825"
            readonly property color crust:     "#11111b"
        }

        IpcHandler {
            target: "bar"

            function toggle(): void {
                bar.visible = !bar.visible;
            }

            function show(): void {
                bar.visible = true;
            }

            function hide(): void {
                bar.visible = false;
            }
        }

        Process {
            id: batteryProcess
            command: ["cat", "/sys/class/power_supply/BAT0/capacity"]
            running: true
            stdout: SplitParser {
                onRead: data => {
                    if (data && data.trim().length > 0) {
                        batteryWidget.capacity = parseInt(data.trim())
                    }
                }
            }
        }

        Process {
            id: batteryStatusProcess
            command: ["cat", "/sys/class/power_supply/BAT0/status"]
            running: true
            stdout: SplitParser {
                onRead: data => {
                    if (data && data.trim().length > 0) {
                        batteryWidget.status = data.trim()
                    }
                }
            }
        }

        Process {
            id: batteryTimeProcess
            command: ["/bin/sh", "/home/rhito/.local/bin/qs-battery-time.sh"]
            running: true
            stdout: SplitParser {
                onRead: data => {
                    if (data !== undefined) {
                        batteryWidget.timeLeft = data.trim()
                    }
                }
            }
        }

        Process {
            id: uptimeProcess
            command: ["cat", "/proc/uptime"]
            running: true
            stdout: SplitParser {
                onRead: data => {
                    if (data && data.trim().length > 0) {
                        const totalSecs = parseInt(data.trim().split(" ")[0]) || 0
                        const days = Math.floor(totalSecs / 86400)
                        const hours = Math.floor((totalSecs % 86400) / 3600)
                        const mins = Math.floor((totalSecs % 3600) / 60)
                        if (days > 0) {
                            uptimeWidget.uptimeText = days + "d " + hours + "h"
                        } else if (hours > 0) {
                            uptimeWidget.uptimeText = hours + "h " + mins + "m"
                        } else {
                            uptimeWidget.uptimeText = mins + "m"
                        }
                    }
                }
            }
        }

        Process {
            id: audioProcess
            command: ["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"]
            running: true
            stdout: SplitParser {
                onRead: data => {
                    if (data && data.trim().length > 0) {
                        const line = data.trim()
                        volumeWidget.muted = line.includes("[MUTED]")
                        const parts = line.split(" ")
                        if (parts.length >= 2) {
                            const val = parseFloat(parts[1])
                            if (!isNaN(val)) {
                                volumeWidget.volume = Math.round(val * 100)
                            }
                        }
                    }
                }
            }
        }

        Process {
            id: brightnessProcess
            command: ["brightnessctl", "-m"]
            running: true
            stdout: SplitParser {
                onRead: data => {
                    if (data && data.trim().length > 0) {
                        const parts = data.trim().split(",")
                        if (parts.length >= 4) {
                            brightnessWidget.brightness = parts[3].replace("%", "")
                        }
                    }
                }
            }
        }

        Process {
            id: powerProfileProcess
            command: ["busctl", "get-property", "net.hadess.PowerProfiles", "/net/hadess/PowerProfiles", "net.hadess.PowerProfiles", "ActiveProfile"]
            running: true
            stdout: SplitParser {
                onRead: data => {
                    if (data && data.trim().length > 0) {
                        const clean = data.trim().replace(/^s\s*\"|\"$/g, "")
                        if (clean.length > 0) {
                            powerProfilesWidget.activeProfile = clean
                        }
                    }
                }
            }
        }

        Process {
            id: runner
        }

        Process {
            id: sysStatsProcess
            command: ["/home/rhito/.local/bin/sys_stats.sh"]
            running: true
            stdout: SplitParser {
                onRead: data => {
                    if (data && data.trim().length > 0) {
                        const parts = data.trim().split("|")
                        if (parts.length >= 3) {
                            sysStats.disk = parseInt(parts[2]) || 0
                        }
                        if (parts.length >= 4) {
                            sysStats.diskFree = parts[3] + "G"
                        }
                    }
                }
            }
        }

        QtObject {
            id: sysStats
            property int disk: 0
            property string diskFree: "--G"
        }

        Timer {
            interval: 5000
            running: true
            repeat: true
            onTriggered: {
                sysStatsProcess.running = true
            }
        }

        Timer {
            interval: 1000
            running: true
            repeat: true
            onTriggered: {
                timeText.now = new Date()
                audioProcess.running = true
                brightnessProcess.running = true
                powerProfileProcess.running = true
            }
        }

        Timer {
            interval: 10000
            running: true
            repeat: true
            onTriggered: {
                batteryProcess.running = true
                batteryStatusProcess.running = true
                batteryTimeProcess.running = true
                uptimeProcess.running = true
            }
        }



        component Sep: Text {
            text: "|"
            font.pixelSize: 13
            font.bold: false
            color: mocha.surface2 // #585b70
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            spacing: 10

            // Workspaces on the left
            RowLayout {
                id: wsInnerRow
                spacing: 6

                Repeater {
                    model: Hyprland.workspaces

                    delegate: Item {
                        required property var modelData

                        visible: modelData.id > 0 && modelData.id <= 10
                        implicitWidth: wsText.implicitWidth + 8
                        implicitHeight: 30

                        Text {
                            id: wsText
                            anchors.centerIn: parent
                            text: modelData.id
                            font.pixelSize: 13
                            font.bold: modelData.focused
                            color: modelData.focused ? mocha.mauve : (modelData.active ? mocha.text : mocha.surface2)
                        }
                    }
                }
            }

            // Center Spacer
            Item {
                Layout.fillWidth: true
            }

            // Right-aligned status widgets separated by |
            RowLayout {
                spacing: 10

                // Uptime
                Text {
                    id: uptimeWidget
                    property string uptimeText: "--"
                    text: "UP " + uptimeText
                    font.pixelSize: 13
                    font.bold: true
                    color: mocha.sapphire
                }

                Sep {}

                // Disk Space Usage (Free in GB)
                Text {
                    text: "DISK " + sysStats.diskFree
                    font.pixelSize: 13
                    font.bold: true
                    color: sysStats.disk >= 90 ? mocha.red : (sysStats.disk >= 75 ? mocha.peach : mocha.green)
                }

                Sep {}

                // Volume & Mute
                Item {
                    implicitWidth: volText.implicitWidth
                    implicitHeight: 30

                    Text {
                        id: volText
                        anchors.centerIn: parent
                        text: volumeWidget.muted ? "VOL Muted" : ("VOL " + volumeWidget.volume + "%")
                        font.pixelSize: 13
                        font.bold: true
                        color: volumeWidget.muted ? mocha.red : mocha.green
                    }

                    QtObject {
                        id: volumeWidget
                        property int volume: 100
                        property bool muted: false
                    }
                }

                Sep {}

                // Brightness
                Item {
                    implicitWidth: brightnessText.implicitWidth
                    implicitHeight: 30

                    Text {
                        id: brightnessText
                        anchors.centerIn: parent
                        text: "BRI " + brightnessWidget.brightness + "%"
                        font.pixelSize: 13
                        font.bold: true
                        color: mocha.yellow
                    }

                    QtObject {
                        id: brightnessWidget
                        property string brightness: "100"
                    }

                    MouseArea {
                        anchors.fill: parent
                        onWheel: wheel => {
                            if (wheel.angleDelta.y > 0) {
                                runner.command = ["brightnessctl", "set", "5%+"]
                            } else {
                                runner.command = ["brightnessctl", "set", "5%-"]
                            }
                            runner.running = true
                            brightnessProcess.running = true
                        }
                    }
                }

                Sep {}

                // Battery
                Text {
                    id: batteryText
                    text: {
                        let base = "BAT " + batteryWidget.capacity + "%"
                        if (batteryWidget.timeLeft !== "") {
                            base += " (" + batteryWidget.timeLeft + ")"
                        } else if (batteryWidget.status === "Charging") {
                            base += " (Charging)"
                        }
                        return base
                    }
                    font.pixelSize: 13
                    font.bold: true
                    color: {
                        if (batteryWidget.status === "Charging") return mocha.green
                        if (batteryWidget.capacity <= 20) return mocha.red
                        return mocha.yellow
                    }
                }

                QtObject {
                    id: batteryWidget
                    property int capacity: 100
                    property string status: "Full"
                    property string timeLeft: ""
                }

                Sep {}

                // Date
                Text {
                    id: dateText
                    text: Qt.formatDate(timeText.now, "ddd, MMM d")
                    font.pixelSize: 13
                    font.bold: true
                    color: mocha.lavender
                }

                Sep {}

                // Time
                Text {
                    id: timeText
                    property var now: new Date()
                    text: Qt.formatTime(now, "hh:mm A")
                    font.pixelSize: 13
                    font.bold: true
                    color: mocha.text
                }

                Sep {}

                // Power Profile Switcher (SAV / PERF)
                RowLayout {
                    id: powerProfilesWidget
                    property string activeProfile: "balanced"
                    spacing: 4

                    function setProfile(profile) {
                        activeProfile = profile
                        runner.command = ["busctl", "set-property", "net.hadess.PowerProfiles", "/net/hadess/PowerProfiles", "net.hadess.PowerProfiles", "ActiveProfile", "s", profile]
                        runner.running = true
                        powerProfileProcess.running = true
                    }

                    Text {
                        text: "SAV"
                        font.pixelSize: 12
                        font.bold: powerProfilesWidget.activeProfile === "power-saver"
                        color: powerProfilesWidget.activeProfile === "power-saver" ? mocha.green : (pSaverMouse.containsMouse ? mocha.text : mocha.surface2)

                        MouseArea {
                            id: pSaverMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: powerProfilesWidget.setProfile("power-saver")
                        }
                    }

                    Text {
                        text: "/"
                        font.pixelSize: 12
                        color: mocha.surface1
                    }

                    Text {
                        text: "PERF"
                        font.pixelSize: 12
                        font.bold: powerProfilesWidget.activeProfile === "performance"
                        color: powerProfilesWidget.activeProfile === "performance" ? mocha.red : (pPerfMouse.containsMouse ? mocha.text : mocha.surface2)

                        MouseArea {
                            id: pPerfMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: powerProfilesWidget.setProfile("performance")
                        }
                    }
                }

                Sep {}

                // Power Controls (REBOOT | POWEROFF)
                RowLayout {
                    spacing: 6

                    Text {
                        text: "REBOOT"
                        font.pixelSize: 12
                        font.bold: true
                        color: rebootMouse.containsMouse ? mocha.yellow : mocha.overlay0

                        MouseArea {
                            id: rebootMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                runner.command = ["systemctl", "reboot"]
                                runner.running = true
                            }
                        }
                    }

                    Text {
                        text: "OFF"
                        font.pixelSize: 12
                        font.bold: true
                        color: powerMouse.containsMouse ? mocha.red : mocha.overlay0

                        MouseArea {
                            id: powerMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                runner.command = ["systemctl", "poweroff"]
                                runner.running = true
                            }
                        }
                    }
                }
            }
        }
    }
}

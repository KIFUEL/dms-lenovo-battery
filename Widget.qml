import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.UPower
import Quickshell.Io
import qs.Common
import qs.Widgets
import qs.Modules.Plugins
import qs.Services

PluginComponent {
    id: root

    layerNamespacePlugin: "dmsLenovoBattery"
    pluginId: "dmsLenovoBattery"

    property bool showTimeRemaining: pluginData.showTimeRemaining ?? false
    property bool showWatts: pluginData.showWatts ?? false

    property bool isConservationModeActive: false
    property string lenovoAcpiId: "/sys/bus/platform/devices/VPC2004:00"
    property string conservationModeAcpiNode: "/conservation_mode"
    property bool hardwareExists: false
    


    Process {
        id: hardwareCheck
        command: ["test", "-d", root.lenovoAcpiId]
        running: true
        onExited: code => {
            root.hardwareExists = (code === 0);
            if (code === 0) statusCheck.running = true;
        }
    }

    Timer {
        interval: (pluginData.refreshInterval || 5) * 1000
        running: root.hardwareExists
        repeat: true
        onTriggered: statusCheck.running = true
    }

    Process {
        id: statusCheck
        command: ["cat", root.lenovoAcpiId + root.conservationModeAcpiNode]
        running: false
        property string caller: ""
        stdout: StdioCollector {
            onStreamFinished: {
                if (this.text == 0) root.isConservationModeActive = false;
                else if (this.text == 1) root.isConservationModeActive = true;
                statusCheck.running = false;
            }
        }
        onExited: {
            if (caller == "toggle") ToastService.showInfo(root.isConservationModeActive ? "Conservation Mode Enabled" : "Conservation Mode Disabled");
            caller = "";
        }
    }

    Process {
        id: toggleProcess
        onExited: code => {
            if (code === 0) {
                statusCheck.caller = "toggle";
                statusCheck.running = true;
            } else {
                ToastService.showError("Error toggling conservation mode");
            }
        }
    }

    function toggleConservationMode() {
        if (toggleProcess.running || statusCheck.running) return;
        const targetValue = root.isConservationModeActive ? "0" : "1";
        toggleProcess.command = ["sh", "-c", `echo ${targetValue} > ${root.lenovoAcpiId}${root.conservationModeAcpiNode}`];
        toggleProcess.running = true;
    }

    function setProfile(profile) {
        if (typeof PowerProfiles === "undefined") {
            ToastService.showError(I18n.tr("power-profiles-daemon not available"));
            return;
        }
        if (PowerProfileWatcher.applyProfile(profile)) return;
        ToastService.showError(I18n.tr("Failed to set power profile"));
    }

    function isActiveProfile(profile) {
        if (typeof PowerProfiles === "undefined") return false;
        return PowerProfiles.profile === profile;
    }

    component BatteryPill: Item {
        id: pill
        property real thickness: 24
        property bool vertical: false
        property bool showNumber: true

        readonly property real level: Math.max(0, Math.min(100, BatteryService.batteryLevel))
        readonly property bool charging: BatteryService.isCharging
        readonly property bool discharging: BatteryService.batteryAvailable && !BatteryService.isCharging && !BatteryService.isPluggedIn
        readonly property bool lowState: BatteryService.isLowBattery && !BatteryService.isCharging
        
        readonly property color fillColor: {
            if (!BatteryService.batteryAvailable) return Theme.surfaceVariant;
            if (pill.level <= 10) return Theme.error;
            if (pill.level <= 20) return typeof Theme.warning !== "undefined" ? Theme.warning : "#FFC107";
            if (BatteryService.isPluggedIn) return Theme.success;
            return Theme.primary;
        }
        
        readonly property color onFillColor: {
            const c = pill.fillColor;
            const lum = 0.299 * c.r + 0.587 * c.g + 0.114 * c.b;
            return lum > 0.5 ? Qt.rgba(0, 0, 0, 0.9) : Qt.rgba(1, 1, 1, 0.95);
        }
        
        readonly property string numberText: Math.round(pill.level).toString() + "%"
        readonly property int glyphSize: Math.round(pill.thickness * 0.55)
        readonly property int boltSize: Math.round(pill.thickness * 0.65)
        readonly property real nubBreadth: Math.round(pill.thickness * 0.16)
        readonly property real nubSpan: Math.round(pill.thickness * 0.46)
        readonly property real bodyLength: Math.round(pill.thickness * 2.2)

        implicitWidth: pill.vertical ? pill.thickness : Math.max(pill.bodyLength, (pill.showNumber ? numRowTrack.width : 0) + pill.thickness * 0.8) + pill.nubBreadth
        implicitHeight: pill.vertical ? Math.max(pill.bodyLength, (pill.showNumber ? numRowTrack.height : 0) + pill.thickness * 0.8) + pill.nubBreadth : pill.thickness

        Rectangle {
            id: body
            x: 0
            y: pill.vertical ? pill.nubBreadth : 0
            width: pill.vertical ? parent.width : parent.width - pill.nubBreadth
            height: pill.vertical ? parent.height - pill.nubBreadth : parent.height
            radius: Math.round(Math.min(width, height) * 0.34)
            color: Theme.withAlpha(Theme.surfaceVariant, 0.9)

            Rectangle {
                id: fill
                radius: body.radius
                color: pill.fillColor
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                width: pill.vertical ? parent.width : Math.round(parent.width * pill.level / 100)
                height: pill.vertical ? Math.round(parent.height * pill.level / 100) : parent.height
                
                Behavior on width { enabled: !pill.vertical; NumberAnimation { duration: Theme.mediumDuration; easing.type: Theme.standardEasing } }
                Behavior on height { enabled: pill.vertical; NumberAnimation { duration: Theme.mediumDuration; easing.type: Theme.standardEasing } }
            }

            Item {
                id: glyphTrack
                anchors.fill: parent
                visible: BatteryService.batteryAvailable
                
                Row {
                    id: numRowTrack
                    spacing: 2
                    anchors.centerIn: parent
                    rotation: pill.vertical ? -90 : 0
                    
                    DankIcon {
                        name: BatteryService.isPluggedIn ? (root.isConservationModeActive ? "shield" : "bolt") : ""
                        size: pill.boltSize
                        color: Theme.surfaceText
                        visible: name !== ""
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    StyledText {
                        text: pill.numberText
                        color: Theme.surfaceText
                        font.pixelSize: pill.glyphSize
                        font.weight: Font.DemiBold
                        visible: pill.showNumber
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }

            Item {
                visible: glyphTrack.visible
                x: fill.x
                y: fill.y
                width: fill.width
                height: fill.height
                clip: true
                Item {
                    x: -fill.x
                    y: -fill.y
                    width: body.width
                    height: body.height
                    
                    Row {
                        spacing: 2
                        anchors.centerIn: parent
                        rotation: pill.vertical ? -90 : 0
                        
                        DankIcon {
                            name: BatteryService.isPluggedIn ? (root.isConservationModeActive ? "shield" : "bolt") : ""
                            size: pill.boltSize
                            color: pill.onFillColor
                            visible: name !== ""
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        StyledText {
                            text: pill.numberText
                            color: pill.onFillColor
                            font.pixelSize: pill.glyphSize
                            font.weight: Font.DemiBold
                            visible: pill.showNumber
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }
            }
        }
        Rectangle {
            visible: !pill.vertical
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: pill.nubBreadth
            height: pill.nubSpan
            radius: Math.round(pill.nubBreadth * 0.35)
            color: Theme.withAlpha(Theme.surfaceVariant, 0.9)
        }
        Rectangle {
            visible: pill.vertical
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            width: pill.nubSpan
            height: pill.nubBreadth
            radius: Math.round(pill.nubBreadth * 0.35)
            color: Theme.withAlpha(Theme.surfaceVariant, 0.9)
        }
    }

    horizontalBarPill: Component {
        BatteryPill {
            vertical: false
            showNumber: true
            thickness: Math.max(22, Theme.barIconSize(root.barThickness, -4, root.barConfig?.maximizeWidgetIcons, root.barConfig?.iconScale))
        }
    }

    verticalBarPill: Component {
        BatteryPill {
            vertical: true
            showNumber: true
            thickness: Math.max(22, Theme.barIconSize(root.barThickness, -4, root.barConfig?.maximizeWidgetIcons, root.barConfig?.iconScale))
        }
    }

    popoutContent: Component {
        PopoutComponent {
            id: popoutColumn

            Item {
                width: parent.width
                implicitHeight: content.implicitHeight + Theme.spacingL * 2

                ColumnLayout {
                    id: content
                    x: Theme.spacingL
                    y: Theme.spacingL
                    width: parent.width - Theme.spacingL * 2
                    spacing: Theme.spacingL

                    // Header
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Theme.spacingM
                        
                        DankIcon {
                            name: BatteryService.getBatteryIcon()
                            size: Theme.iconSizeLarge
                            color: BatteryService.isCharging ? Theme.primary : (BatteryService.isLowBattery ? Theme.error : Theme.surfaceText)
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: Theme.spacingXS

                            RowLayout {
                                spacing: Theme.spacingS
                                StyledText {
                                    text: BatteryService.batteryLevel + "%"
                                    font.pixelSize: Theme.fontSizeLarge
                                    font.weight: Font.Bold
                                }
                                StyledText {
                                    Layout.fillWidth: true
                                    text: BatteryService.batteryStatus
                                    font.pixelSize: Theme.fontSizeLarge
                                }
                            }

                            StyledText {
                                Layout.fillWidth: true
                                text: BatteryService.formatTimeRemaining() + " remaining"
                                font.pixelSize: Theme.fontSizeSmall
                                opacity: 0.7
                                visible: !BatteryService.isPluggedIn && !(BatteryService.formatTimeRemaining() === "Unknown")
                            }
                            StyledText {
                                Layout.fillWidth: true
                                text: BatteryService.formatTimeRemaining() + " to full"
                                font.pixelSize: Theme.fontSizeSmall
                                opacity: 0.7
                                visible: BatteryService.isPluggedIn && !(BatteryService.formatTimeRemaining() === "Unknown")
                            }
                        }

                        DankActionButton {
                            iconName: "Close"
                            onClicked: root.closePopout()
                        }
                    }

                    // Stats cards
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Theme.spacingM
                        
                        StyledRect {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 90
                            Layout.preferredHeight: 90
                            color: Theme.surfaceContainerHighest
                            radius: Theme.cornerRadius
                            border.width: 1
                            border.color: Theme.surfaceContainerHigh
                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: Theme.spacingXS
                                StyledText {
                                    text: "Health"
                                    font.pixelSize: Theme.fontSizeSmall
                                    color: Theme.primary
                                    Layout.alignment: Text.AlignHCenter
                                }
                                StyledText {
                                    text: BatteryService.batteryHealth
                                    font.pixelSize: Theme.fontSizeLarge
                                    font.weight: Font.Bold
                                    Layout.alignment: Text.AlignHCenter
                                }
                            }
                        }

                        StyledRect {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 90
                            Layout.preferredHeight: 90
                            color: Theme.surfaceContainerHighest
                            radius: Theme.cornerRadius
                            border.width: 1
                            border.color: Theme.surfaceContainerHigh
                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: Theme.spacingXS
                                StyledText {
                                    text: "Capacity"
                                    font.pixelSize: Theme.fontSizeSmall
                                    color: Theme.primary
                                    Layout.alignment: Text.AlignHCenter
                                }
                                StyledText {
                                    text: BatteryService.batteryCapacity > 0 ? BatteryService.batteryCapacity.toFixed(1) + " Wh" : I18n.tr("Unknown")
                                    font.pixelSize: Theme.fontSizeLarge
                                    font.weight: Font.Bold
                                    Layout.alignment: Text.AlignHCenter
                                }
                            }
                        }

                        StyledRect {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 90
                            Layout.preferredHeight: 90
                            color: Theme.surfaceContainerHighest
                            radius: Theme.cornerRadius
                            border.width: 1
                            border.color: Theme.surfaceContainerHigh
                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: Theme.spacingXS
                                StyledText {
                                    text: "Watts"
                                    font.pixelSize: Theme.fontSizeSmall
                                    color: Theme.primary
                                    Layout.alignment: Text.AlignHCenter
                                }
                                StyledText {
                                    property bool isOnAC: BatteryService.isCharging || BatteryService.isPluggedIn
                                    property bool isDischarging: !BatteryService.isCharging && !BatteryService.isPluggedIn
                                    text: (isOnAC ? "+" : (isDischarging ? "-" : "")) + Math.abs(BatteryService.changeRate).toFixed(1) + " W"
                                    color: isOnAC ? Theme.success : Theme.error
                                    font.pixelSize: Theme.fontSizeLarge
                                    font.weight: Font.Bold
                                    Layout.alignment: Text.AlignHCenter
                                }
                            }
                        }
                    }

                    // Power profile selector
                    DankButtonGroup {
                        id: profileButtonGroup
                        property var profileModel: typeof PowerProfileWatcher !== "undefined" ? PowerProfileWatcher.availableProfiles : []
                        property int currentProfileIndex: typeof PowerProfiles === "undefined" ? 1 : profileModel.findIndex(p => root.isActiveProfile(p))
                        
                        model: profileModel.map(profile => Theme.getPowerProfileLabel(profile))
                        currentIndex: currentProfileIndex
                        selectionMode: "single"
                        Layout.alignment: Qt.AlignHCenter
                        onSelectionChanged: (index, selected) => {
                            if (selected) root.setProfile(profileModel[index]);
                        }
                        visible: typeof PowerProfiles !== "undefined" && profileModel.length > 0
                    }

                    // Lenovo Conservation Limit
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Theme.spacingL
                        visible: root.hardwareExists
                        Layout.topMargin: Theme.spacingM

                        // Header
                        RowLayout {
                            Layout.alignment: Qt.AlignHCenter
                            DankIcon {
                                name: "battery_android_shield"
                                size: Theme.iconSize
                                color: root.isConservationModeActive ? Theme.primary : Theme.surfaceText
                            }
                            StyledText {
                                text: "Conservation Mode"
                                font.pixelSize: Theme.fontSizeMedium
                                font.weight: Font.Bold
                            }
                        }

                        DankButtonGroup {
                            Layout.alignment: Qt.AlignHCenter
                            model: ["Disabled", "Enabled"]
                            currentIndex: root.isConservationModeActive ? 1 : 0
                            selectionMode: "single"
                            onSelectionChanged: (index, selected) => {
                                if (!selected) return;
                                const desiredState = index === 1;
                                if (desiredState !== root.isConservationModeActive) {
                                    root.toggleConservationMode();
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    popoutWidth: 450
    popoutHeight: 500
}

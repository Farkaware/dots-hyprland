import QtQuick
import QtQuick.Controls
import QtQuick.Effects

// SDDM greeter styled after the illogical-impulse lock screen.
// Colors and wallpaper come from `config` (theme.conf + theme.conf.user).
Rectangle {
    id: root
    width: 1920
    height: 1080
    color: config.surface

    readonly property real s: Math.max(0.75, Math.min(width / 1920, height / 1080) * 1.15)
    readonly property string fontFamily: fontLoader.status === FontLoader.Ready ? fontLoader.name : "sans-serif"
    readonly property string iconFamily: "Material Symbols Rounded"

    property int userIndex: userModel.lastIndex >= 0 ? userModel.lastIndex : 0
    property int sessionIndex: sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : 0
    property bool busy: false

    FontLoader { id: fontLoader; source: "file://" + config.fontFile }

    // Hidden views expose model data (SDDM models are only readable through delegates).
    ListView {
        id: users
        width: 1; height: 1; opacity: 0 // zero-size views create no delegates
        model: userModel
        currentIndex: root.userIndex
        delegate: Item {
            required property string name
            required property string realName
            required property string icon
        }
    }
    ListView {
        id: sessions
        width: 1; height: 1; opacity: 0 // zero-size views create no delegates
        model: sessionModel
        currentIndex: root.sessionIndex
        delegate: Item { required property string name }
    }
    readonly property string userName: users.currentItem ? users.currentItem.name : userModel.lastUser
    readonly property string displayName: users.currentItem && users.currentItem.realName ? users.currentItem.realName : userName
    readonly property string sessionName: sessions.currentItem ? sessions.currentItem.name : ""

    function login() {
        if (busy) return
        busy = true
        errorText.text = ""
        sddm.login(userName, password.text, sessionIndex)
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            root.busy = false
            password.text = ""
            errorText.text = "Incorrect password"
            shake.restart()
            password.forceActiveFocus()
        }
    }

    // ---------------------------------------------------------------- Wallpaper
    Image {
        id: wallpaper
        anchors.fill: parent
        source: "file://" + config.wallpaper
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        visible: false
    }
    MultiEffect {
        anchors.fill: parent
        source: wallpaper
        visible: wallpaper.status === Image.Ready
        autoPaddingEnabled: false // padding made the blurred texture stop short of the bottom edge
        blurEnabled: true
        blurMax: 64
        blur: password.activeFocus && password.text.length > 0 ? 1.0 : 0.55
        brightness: -0.12
        Behavior on blur { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
    }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.alpha(config.surface, 0.25) }
            GradientStop { position: 0.55; color: Qt.alpha(config.surface, 0.0) }
            GradientStop { position: 1.0; color: Qt.alpha(config.surface, 0.7) }
        }
    }

    // -------------------------------------------------------------------- Clock
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: parent.height * 0.14
        spacing: -8 * root.s

        Text {
            id: clock
            anchors.horizontalCenter: parent.horizontalCenter
            font.family: root.fontFamily
            font.pixelSize: 132 * root.s
            font.weight: Font.Medium
            color: config.on_surface
            text: Qt.formatTime(new Date(), "hh:mm")
        }
        Text {
            id: date
            anchors.horizontalCenter: parent.horizontalCenter
            font.family: root.fontFamily
            font.pixelSize: 22 * root.s
            color: config.on_surface_variant
            text: Qt.formatDate(new Date(), "dddd, d MMMM")
        }
        Timer {
            interval: 1000; running: true; repeat: true
            onTriggered: {
                clock.text = Qt.formatTime(new Date(), "hh:mm")
                date.text = Qt.formatDate(new Date(), "dddd, d MMMM")
            }
        }
    }

    // -------------------------------------------------------------- Login card
    Column {
        id: card
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: parent.height * 0.16
        spacing: 14 * root.s

        // Avatar: AccountsService icon if present, else the initial.
        Rectangle {
            id: avatar
            anchors.horizontalCenter: parent.horizontalCenter
            width: 88 * root.s; height: width; radius: width / 2
            color: config.primary_container
            clip: true
            Text {
                anchors.centerIn: parent
                visible: face.status !== Image.Ready
                font.family: root.fontFamily
                font.pixelSize: parent.width * 0.45
                font.weight: Font.Medium
                color: config.on_primary_container
                text: root.displayName.charAt(0).toUpperCase()
            }
            Image {
                id: face
                anchors.fill: parent
                // SDDM falls back to its generic face; the initial looks better than that
                source: users.currentItem && !users.currentItem.icon.includes("/sddm/faces/") ? users.currentItem.icon : ""
                fillMode: Image.PreserveAspectCrop
                visible: false
            }
            MultiEffect {
                anchors.fill: parent
                source: face
                visible: face.status === Image.Ready
                maskEnabled: true
                maskSource: avatarMask
            }
            Rectangle {
                id: avatarMask
                anchors.fill: parent; radius: width / 2
                visible: false; layer.enabled: true
            }
        }

        // Name; click to switch user when there are several.
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            font.family: root.fontFamily
            font.pixelSize: 22 * root.s
            font.weight: Font.Medium
            color: config.on_surface
            text: root.displayName + (userModel.count > 1 ? "  ▾" : "")
            MouseArea {
                anchors.fill: parent
                enabled: userModel.count > 1
                cursorShape: Qt.PointingHandCursor
                onClicked: root.userIndex = (root.userIndex + 1) % userModel.count
            }
        }

        // Password pill
        Rectangle {
            id: field
            anchors.horizontalCenter: parent.horizontalCenter
            width: 340 * root.s; height: 52 * root.s; radius: height / 2
            color: Qt.alpha(config.surface_container_high, 0.85)
            border.width: password.activeFocus ? 2 : 0
            border.color: config.primary

            transform: Translate { id: shakeOffset }
            SequentialAnimation {
                id: shake
                loops: 2
                NumberAnimation { target: shakeOffset; property: "x"; to: -10; duration: 50 }
                NumberAnimation { target: shakeOffset; property: "x"; to: 10; duration: 100 }
                NumberAnimation { target: shakeOffset; property: "x"; to: 0; duration: 50 }
            }

            TextField {
                id: password
                anchors.left: parent.left
                anchors.right: submit.left
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: 22 * root.s
                anchors.rightMargin: 8 * root.s
                background: null
                echoMode: TextInput.Password
                passwordCharacter: "●"
                font.family: root.fontFamily
                font.pixelSize: 17 * root.s
                font.letterSpacing: echoMode === TextInput.Password && text.length ? 3 : 0
                color: config.on_surface
                placeholderText: root.busy ? "Signing in…" : "Password"
                placeholderTextColor: config.on_surface_variant
                selectionColor: config.secondary_container
                selectedTextColor: config.on_secondary_container
                enabled: !root.busy
                focus: true
                Keys.onReturnPressed: root.login()
                Keys.onEnterPressed: root.login()
                Component.onCompleted: forceActiveFocus()
            }

            Rectangle {
                id: submit
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.rightMargin: 6 * root.s
                width: parent.height - 12 * root.s; height: width; radius: width / 2
                color: password.text.length ? config.primary : "transparent"
                Behavior on color { ColorAnimation { duration: 150 } }
                Text {
                    anchors.centerIn: parent
                    font.family: root.iconFamily
                    font.pixelSize: 22 * root.s
                    color: password.text.length ? config.on_primary : config.on_surface_variant
                    text: "arrow_forward"
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.login()
                }
            }
        }

        Text {
            id: errorText
            anchors.horizontalCenter: parent.horizontalCenter
            font.family: root.fontFamily
            font.pixelSize: 14 * root.s
            color: config.error
            text: keyboard.capsLock ? "Caps Lock is on" : ""
            height: 18 * root.s
        }
    }

    // ------------------------------------------------------------ Bottom bar
    component Chip: Rectangle {
        id: chip
        property string icon
        property string label
        signal clicked
        height: 44 * root.s
        width: row.implicitWidth + (label ? 32 : 22) * root.s
        radius: height / 2
        color: hover.containsMouse ? Qt.alpha(config.secondary_container, 0.95) : Qt.alpha(config.surface_container_high, 0.7)
        Behavior on color { ColorAnimation { duration: 120 } }
        Row {
            id: row
            anchors.centerIn: parent
            spacing: 8 * root.s
            Text {
                anchors.verticalCenter: parent.verticalCenter
                font.family: root.iconFamily
                font.pixelSize: 22 * root.s
                color: hover.containsMouse ? config.on_secondary_container : config.on_surface
                text: chip.icon
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: chip.label.length > 0
                font.family: root.fontFamily
                font.pixelSize: 15 * root.s
                color: hover.containsMouse ? config.on_secondary_container : config.on_surface
                text: chip.label
            }
        }
        MouseArea {
            id: hover
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: chip.clicked()
        }
    }

    Chip {
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.margins: 28 * root.s
        icon: "desktop_windows"
        label: root.sessionName
        onClicked: root.sessionIndex = (root.sessionIndex + 1) % sessionModel.count
    }

    Row {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 28 * root.s
        spacing: 10 * root.s
        Chip { icon: "bedtime"; visible: sddm.canSuspend; onClicked: sddm.suspend() }
        Chip { icon: "restart_alt"; visible: sddm.canReboot; onClicked: sddm.reboot() }
        Chip { icon: "power_settings_new"; visible: sddm.canPowerOff; onClicked: sddm.powerOff() }
    }
}

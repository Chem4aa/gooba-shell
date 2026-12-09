import QtQuick
import QtQuick.Controls.Basic
Button {
    id: control
    property bool selected: false
    property bool subtle: false
    property bool pill: false
    property string hint: ""
    property string iconName: ""
    property url iconSource: ""
    property int iconSize: 20
    property bool accentIcon: false
    implicitHeight: 36
    implicitWidth: Math.max(36,contentItem.implicitWidth+22)
    hoverEnabled: true
    padding: 9
    font.family: Store.config.appearance.font
    font.pixelSize: Store.config.appearance.fontSize
    property bool showText: iconName === ""
    property bool alignLeft: false
    contentItem: Item {
        implicitWidth:(control.iconName!==""?control.iconSize:0)+(control.showText && control.text!==""?label.implicitWidth+(control.iconName!==""?8:0):0)
        implicitHeight:Math.max(control.iconName!==""?control.iconSize:0,control.showText && control.text!==""?label.implicitHeight:0)
        opacity:control.enabled?1:.4
        Row {
            width:Math.max(control.iconName!==""?control.iconSize:0,Math.min(parent.width,parent.implicitWidth));height:parent.height
            x:control.alignLeft?0:(parent.width-width)/2;spacing:8
            Item {
                visible:control.iconName!=="";width:control.iconSize;height:control.iconSize;anchors.verticalCenter:parent.verticalCenter
                IsleIcon { anchors.fill:parent;visible:appIcon.status!==Image.Ready;name:control.iconName;color:control.selected?Store.colors.background:control.accentIcon?Store.accent:Store.ink }
                Image { id:appIcon;anchors.fill:parent;source:control.iconSource;visible:status===Image.Ready;fillMode:Image.PreserveAspectFit;sourceSize:Qt.size(control.iconSize*2,control.iconSize*2) }
            }
            IsleText { id:label;visible:control.showText && text!=="";text:control.text;width:Math.max(0,parent.width-(control.iconName!==""?control.iconSize+8:0));height:parent.height;color:control.selected?Store.colors.background:Store.ink }
        }
    }
    background: Rectangle {
        radius: control.pill ? height / 2 : (Store.slimeTheme ? Math.min(height / 2, 14) : 10)
        color: control.selected ? Store.accent : control.down ? Qt.alpha(Store.accent,.3) : control.hovered ? Qt.alpha(Store.accent,.17) : control.subtle ? "transparent" : Qt.alpha(Store.colors.card, Store.slimeTheme ? 0.76 : 1)
        border.width: control.activeFocus ? 2 : 1
        border.color: control.activeFocus ? Store.accent : (Store.slimeTheme && (control.selected || control.hovered)) ? Qt.alpha(Store.accent, control.selected ? 0.85 : 0.55) : Qt.alpha(Store.slimeTheme ? Store.accent : Store.colors.border, control.subtle ? 0 : (Store.slimeTheme ? 0.30 : 0.7))
        Behavior on color { ColorAnimation { duration: Store.motion ? 100 : 0 } }
        // Luminous outer halo on selected/hovered Slime buttons
        Rectangle {
            visible: Store.slimeTheme && Store.glassEffect && (control.selected || control.hovered)
            anchors.fill: parent
            anchors.margins: -3
            radius: parent.radius + 3
            color: "transparent"
            border.width: 3
            border.color: Qt.alpha(Store.accent, control.selected ? 0.28 : 0.14)
            z: -1
        }
    }
    IsleToolTip { visible:control.hovered && control.hint!=="";text:control.hint }
    Accessible.name: hint || text
}

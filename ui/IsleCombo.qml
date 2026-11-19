import QtQuick
import QtQuick.Controls.Basic
ComboBox {
 id:control
 property var optionLabels:({})
 function label(index){let value=textAt(index);return optionLabels[value] || value}
 implicitHeight:40
 implicitWidth:200
 font.family:Store.config.appearance.font;font.pixelSize:Store.config.appearance.fontSize
 leftPadding:12;rightPadding:34
 palette.window:Store.colors.card;palette.base:Store.colors.card;palette.text:Store.ink
 palette.button:Store.colors.card;palette.buttonText:Store.ink;palette.windowText:Store.ink
 palette.highlight:Store.accent;palette.highlightedText:Store.ink
 contentItem:Text{text:control.displayText;color:control.enabled?Store.ink:Store.muted;font:control.font;verticalAlignment:Text.AlignVCenter;elide:Text.ElideRight}
 background:Rectangle{radius:10;color:Store.colors.card;border.width:1;border.color:control.activeFocus || control.hovered?Store.accent:Store.colors.border}
 indicator:IsleText{x:control.width-width-12;anchors.verticalCenter:parent.verticalCenter;text:"⌄";color:Store.accent}
 delegate:ItemDelegate {
  required property int index
  width:control.width;implicitHeight:38
  highlighted:control.highlightedIndex===index
  contentItem:Text{text:control.label(index);color:Store.ink;font:control.font;elide:Text.ElideRight;verticalAlignment:Text.AlignVCenter}
  background:Rectangle{radius:8;color:parent.highlighted || parent.hovered?Qt.alpha(Store.accent,.22):"transparent"}
 }
 popup:Popup {
  y:control.height+6;width:control.width;padding:6
  implicitHeight:Math.min(310,contentItem.implicitHeight+12)
  palette.window:Store.colors.card;palette.text:Store.ink
  background:Rectangle{radius:12;color:Store.colors.background;border.width:1;border.color:Store.colors.border}
  contentItem:ListView {
   implicitHeight:contentHeight;clip:true
   model:control.popup.visible?control.delegateModel:null
   currentIndex:control.highlightedIndex
   ScrollIndicator.vertical:ScrollIndicator{palette.mid:Store.accent}
  }
 }
}

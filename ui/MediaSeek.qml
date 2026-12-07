import QtQuick
import QtQuick.Controls.Basic
Slider {
 id:root;implicitHeight:24;implicitWidth:160
 background:Rectangle{x:root.leftPadding;y:root.topPadding+root.availableHeight/2-height/2;width:root.availableWidth;height:5;radius:3;color:Store.colors.border
  Rectangle{width:root.visualPosition*parent.width;height:parent.height;radius:3;color:Store.accent}
 }
 handle:Rectangle{x:root.leftPadding+root.visualPosition*(root.availableWidth-width);y:root.topPadding+root.availableHeight/2-height/2;width:root.pressed?18:14;height:width;radius:width/2;color:Store.ink;border.width:2;border.color:Store.accent}
}

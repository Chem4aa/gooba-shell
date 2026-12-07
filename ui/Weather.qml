import QtQuick
import QtQuick.Layouts
ColumnLayout {
 id:root
 spacing:14
 readonly property var forecastData:Store.weather
 readonly property var current:forecastData.current || {}
 readonly property var daily:forecastData.daily || {}
 function condition(code){if(code===0)return "Clear";if(code<=3)return "Cloudy";if(code<=48)return "Fog";if(code<=67)return "Rain";if(code<=77)return "Snow";if(code<=82)return "Showers";if(code<=86)return "Snow showers";return "Thunderstorms"}
 Component.onCompleted:Store.send({op:"weather"})
 Timer{interval:900000;running:true;repeat:true;onTriggered:Store.send({op:"weather"})}
 RowLayout {
  Layout.fillWidth:true
  IsleText{text:forecastData.place || "Your weather";font.pixelSize:22;Layout.fillWidth:true;wrapMode:Text.WordWrap}
  IsleButton{iconName:"settings";hint:"Weather settings";onClicked:{Store.section="Weather";Store.open("settings")}}
  IsleButton{iconName:"reboot";hint:"Check weather";enabled:!Store.weatherLoading;onClicked:Store.send({op:"weather"})}
 }
 IsleText{text:Store.weatherLoading?"Updating…":Store.weatherError;visible:text!=="";color:Store.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
 RowLayout {
  visible:forecastData.current!==undefined;spacing:22;Layout.fillWidth:true
  Item {
   Layout.preferredWidth:78;Layout.preferredHeight:78
   Rectangle{visible:Store.slimeTheme;anchors.centerIn:parent;width:72;height:72;radius:36;color:Qt.alpha(Store.accent,0.16);border.width:1;border.color:Qt.alpha(Store.accent,0.45)}
   IsleIcon{anchors.centerIn:parent;name:"weather";color:Store.accent;width:Store.slimeTheme?46:72;height:Store.slimeTheme?46:72}
  }
  ColumnLayout{
   Layout.fillWidth:true
   IsleText{text:(root.current.temperature_2m ?? "—")+(root.forecastData.unit || "");font.pixelSize:Store.slimeTheme?46:42;font.bold:Store.slimeTheme;color:Store.accent}
   IsleText{text:root.condition(root.current.weather_code);font.pixelSize:18}
   IsleText{text:"Feels like "+root.current.apparent_temperature+(root.forecastData.unit || "")+"  ·  Humidity "+root.current.relative_humidity_2m+"%  ·  Wind "+root.current.wind_speed_10m+" km/h";color:Store.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
  }
 }
 RowLayout {
  Layout.fillWidth:true;spacing:8
  Repeater{model:root.daily.time || []
   delegate:Tile{
    required property string modelData
    required property int index
    Layout.fillWidth:true;Layout.minimumWidth:0;implicitHeight:132
    ColumnLayout{anchors.fill:parent;anchors.margins:8;spacing:6
     IsleText{text:Qt.formatDate(new Date(modelData+"T12:00:00"),"ddd");Layout.alignment:Qt.AlignHCenter}
     IsleIcon{name:"weather";color:Store.accent;Layout.alignment:Qt.AlignHCenter}
     IsleText{text:Math.round(root.daily.temperature_2m_max[index])+"° / "+Math.round(root.daily.temperature_2m_min[index])+"°";Layout.alignment:Qt.AlignHCenter;font.pixelSize:12}
     IsleText{text:(root.daily.precipitation_probability_max[index] ?? 0)+"% rain";color:Store.muted;font.pixelSize:11;Layout.alignment:Qt.AlignHCenter}
    }
   }
  }
 }
 Item{Layout.fillHeight:true}
 IsleText{text:(forecastData.stale?"Offline · cached forecast · ":"")+(forecastData.fetched?"Updated "+Qt.formatDateTime(new Date(forecastData.fetched*1000),"ddd hh:mm")+" · ":"")+"Weather: Open-Meteo · Location: GeoNames";font.pixelSize:11;color:Store.muted}
}

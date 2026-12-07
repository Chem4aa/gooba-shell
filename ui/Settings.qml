import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic

Item {
    id: root
    property string filterText: ""
    readonly property var sections: [
        {name:"Island", icon:"home", note:""},
        {name:"Displays", icon:"monitor", note:""},
        {name:"Appearance", icon:"wallpaper", note:""},
        {name:"Dashboard", icon:"modules", note:""},
        {name:"Bar", icon:"clock", note:""},
        {name:"Sound", icon:"volume", note:""},
        {name:"Devices", icon:"network", note:""},
        {name:"Dock", icon:"modules", note:""},
        {name:"Special workspaces", icon:"windows", note:""},
        {name:"Shortcuts", icon:"keyboard", note:""},
        {name:"Weather", icon:"weather", note:""},
        {name:"Keyboard", icon:"keyboard", note:""},
        {name:"Mouse & touchpad", icon:"mouse", note:""},
        {name:"Windows", icon:"windows", note:""},
        {name:"Default apps", icon:"modules", note:""},
        {name:"Wallpaper", icon:"wallpaper", note:""},
        {name:"Search", icon:"search", note:""},
        {name:"Notifications", icon:"notifications", note:""},
        {name:"Game mode", icon:"cpu", note:""},
        {name:"Session", icon:"session", note:""},
        {name:"Security", icon:"lock", note:""},
        {name:"Advanced", icon:"settings", note:""}
    ]
    readonly property var groups:[
        {name:"Personalization",icon:"wallpaper",pages:["Appearance","Wallpaper"]},
        {name:"Desktop",icon:"home",pages:["Island","Dashboard","Bar","Dock","Windows","Special workspaces"]},
        {name:"Hardware",icon:"monitor",pages:["Displays","Sound","Devices"]},
        {name:"Input",icon:"keyboard",pages:["Keyboard","Mouse & touchpad","Shortcuts"]},
        {name:"Apps & services",icon:"modules",pages:["Default apps","Search","Notifications","Weather"]},
        {name:"Gaming & session",icon:"session",pages:["Game mode","Session"]},
        {name:"System",icon:"settings",pages:["Security","Advanced"]}
    ]
    readonly property var activeGroup:groups.find(g=>g.pages.indexOf(Store.section)>=0)||groups[0]
    function selectPage(name){Store.section=name;if(name==="Devices"||name==="Sound")Store.send({op:"devices"});if(name==="Advanced")Store.send({op:"doctor"});}
    function matches(name){return !filterText || name.toLowerCase().indexOf(filterText.toLowerCase())>=0 || Store.catalog.some(r=>r.section===name&&(r.label+" "+r.key+" "+r.description).toLowerCase().indexOf(filterText.toLowerCase())>=0);}
    RowLayout {
        anchors.fill:parent; anchors.margins:20; spacing:20
        ColumnLayout {
            Layout.preferredWidth:210; Layout.minimumWidth:185; Layout.maximumWidth:240
            Layout.fillHeight:true; spacing:12
            RowLayout {
                Layout.fillWidth:true; spacing:10
                BrandIcon{color:Store.accent;Layout.preferredWidth:34;Layout.preferredHeight:34}
                ColumnLayout{spacing:0;Layout.fillWidth:true
                    IsleText{text:"Settings";font.pixelSize:22;font.bold:true}
                    RowLayout{spacing:6
                        Rectangle{width:7;height:7;radius:4;color:Store.connected?"#74d7a0":"#e6aa68"}
                        IsleText{text:"GOOBA SHELL";font.pixelSize:10;font.bold:true;color:Store.muted}
                    }
                }
            }
            Field { id:search;Layout.fillWidth:true;placeholderText:"Search…";onTextChanged:{root.filterText=text;if(text && !root.matches(Store.section)){let match=root.sections.find(s=>root.matches(s.name));if(match)root.selectPage(match.name);}} }
            ScrollView {
                id:navScroll;Layout.fillWidth:true;Layout.fillHeight:true;clip:true;contentWidth:availableWidth
                ColumnLayout {
                    width:navScroll.availableWidth;spacing:4
                    Repeater {
                        model:root.groups.filter(g=>g.pages.some(p=>root.matches(p)))
                        delegate:IsleButton {
                            required property var modelData
                            Layout.fillWidth:true;implicitHeight:40
                            iconName:modelData.icon;iconSize:18
                            text:modelData.name;showText:true;alignLeft:true;hint:modelData.pages.join(" · ")
                            selected:root.activeGroup.name===modelData.name;subtle:true
                            onClicked:root.selectPage(modelData.pages.find(p=>root.matches(p))||modelData.pages[0])
                        }
                    }
                }
            }
        }
        Rectangle{Layout.fillHeight:true;width:1;color:Store.colors.border}
        ColumnLayout {
            Layout.fillWidth:true;Layout.fillHeight:true;spacing:12
            RowLayout {
                Layout.fillWidth:true;spacing:12
                IsleText{text:Store.section;font.pixelSize:22;font.bold:true;Layout.fillWidth:true}
                IsleButton{iconName:"close";hint:"Close settings";subtle:true;onClicked:Store.closeSettings()}
            }
            Flow {
                visible:root.activeGroup.pages.length>1
                Layout.fillWidth:true;spacing:6
                Repeater{model:root.activeGroup.pages.filter(p=>root.matches(p))
                    IsleButton{required property string modelData;text:modelData;showText:true;subtle:true;selected:Store.section===modelData;onClicked:root.selectPage(modelData)}
                }
            }
            RowLayout {
                visible:Store.displayPreview!==null;Layout.fillWidth:true
                IsleText {Layout.fillWidth:true;text:"Keep layout? " + Math.max(0,Math.ceil((Store.displayPreview ? Store.displayPreview.deadline : 0)-Store.displayNow)) + "s";color:Store.accent}
                IsleButton{text:"Revert";showText:true;onClicked:Store.send({op:"displays-revert"})}
                IsleButton{text:"Keep";showText:true;selected:true;onClicked:Store.send({op:"displays-keep"})}
            }
            Loader {
                Layout.fillWidth:true;Layout.fillHeight:true
                visible:active
                active:["Security","Dashboard","Devices","Sound","Default apps","Displays"].indexOf(Store.section)>=0
                sourceComponent:Store.section==="Security"?securityPage:Store.section==="Displays"?displaysPage:Store.section==="Dashboard"?modulesPage:Store.section==="Sound"?soundPage:Store.section==="Default apps"?appsPage:devicesPage
            }
            ScrollView {
                id:scroll;visible:["Security","Dashboard","Devices","Sound","Default apps","Displays"].indexOf(Store.section)<0;Layout.fillWidth:true;Layout.fillHeight:true;clip:true;contentWidth:availableWidth
                ColumnLayout {
                    width:scroll.availableWidth;spacing:7
                    // Visual Shell Theme picker (Slime vs Legacy) at top of Appearance
                    Tile {
                        visible:Store.section==="Appearance" && (root.filterText==="" || "shell theme slime legacy".indexOf(root.filterText.toLowerCase())>=0)
                        Layout.fillWidth:true;implicitHeight:118
                        ColumnLayout {
                            anchors.fill:parent;anchors.margins:14;spacing:10
                            RowLayout {
                                Layout.fillWidth:true
                                IsleText{text:"Shell theme";font.bold:true;Layout.fillWidth:true}
                                IsleText{text:"Colors always follow your wallpaper";font.pixelSize:11;color:Store.muted}
                            }
                            RowLayout {
                                Layout.fillWidth:true;Layout.fillHeight:true;spacing:10
                                Repeater {
                                    model:[
                                        {id:"slime",title:"Slime",sub:"Minimal metaball island & liquid motion",icon:"isle"},
                                        {id:"legacy",title:"Legacy",sub:"Classic Gooba Shell layout",icon:"windows"}
                                    ]
                                    delegate:Rectangle {
                                        required property var modelData
                                        readonly property bool active:Store.shellTheme===modelData.id
                                        Layout.fillWidth:true;Layout.fillHeight:true;radius:14
                                        color:active?Qt.alpha(Store.accent,.18):Qt.alpha(Store.colors.background,.55)
                                        border.width:active?2:1
                                        border.color:active?Store.accent:(thHover.hovered?Qt.alpha(Store.accent,.55):Store.colors.border)
                                        HoverHandler{id:thHover}
                                        MouseArea{anchors.fill:parent;cursorShape:Qt.PointingHandCursor;enabled:!Store.settingsPending["appearance.theme"];onClicked:Store.set("appearance.theme",modelData.id)}
                                        RowLayout {
                                            anchors.fill:parent;anchors.leftMargin:14;anchors.rightMargin:14;spacing:12
                                            Rectangle {
                                                Layout.preferredWidth:34;Layout.preferredHeight:34;radius:17
                                                color:active?Store.accent:Qt.alpha(Store.accent,.16)
                                                IsleIcon{anchors.centerIn:parent;width:18;height:18;name:modelData.icon;color:active?Store.colors.background:Store.accent}
                                            }
                                            ColumnLayout {
                                                Layout.fillWidth:true;spacing:2
                                                IsleText{text:modelData.title;font.bold:true;color:active?Store.accent:Store.ink}
                                                IsleText{text:modelData.sub;font.pixelSize:11;color:Store.muted;Layout.fillWidth:true;elide:Text.ElideRight}
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                    Loader{active:Store.section==="Appearance";visible:active;Layout.fillWidth:true;source:"AppearanceAssets.qml"}
                    Loader{active:Store.section==="Shortcuts";visible:active;Layout.fillWidth:true;source:"Shortcuts.qml"}
                    Loader{active:Store.section==="Dock";visible:active;Layout.fillWidth:true;source:"DockSettings.qml"}
                    IsleButton{visible:Store.section==="Special workspaces";text:"Open panel";iconName:"windows";showText:true;onClicked:{Store.closeSettings();Store.open("specials")}}
                    Repeater {
                        model:Store.catalog.filter(row=>row.section===Store.section && ["appearance.theme","appearance.mainIcon","appearance.font","appearance.iconTheme","appearance.cursorTheme"].indexOf(row.key)<0 && (root.filterText==="" || (row.label+" "+row.key+" "+(row.description || "")).toLowerCase().indexOf(root.filterText.toLowerCase())>=0))
                        delegate:Tile {
                            id:row;required property var modelData
                            readonly property bool isBool:modelData.kind==="bool"
                            readonly property bool isOn:isBool && !!Store.setting(modelData.key)
                            Layout.fillWidth:true;implicitHeight:54
                            enabled:(modelData.key!=="notifications.monitor" || Store.config.notifications.monitorMode==="main") && (modelData.key!=="island.width" || Store.config.bar.widthMode==="fixed") && (["notifications.x","notifications.y"].indexOf(modelData.key)<0 || Store.config.notifications.position==="custom") && (["notifications.cpuThreshold","notifications.memoryThreshold","notifications.gpuThreshold","notifications.diskThreshold","notifications.alertCooldown"].indexOf(modelData.key)<0 || !!Store.config.notifications.usageAlerts)
                            opacity:enabled?1:.45
                            border.color:rowHover.hovered && isBool ? Store.accent : Store.colors.border
                            HoverHandler{id:rowHover}
                            MouseArea {
                                anchors.fill:parent;visible:row.isBool
                                enabled:row.enabled && !Store.settingsPending[row.modelData.key]
                                cursorShape:Qt.PointingHandCursor
                                onClicked:Store.set(row.modelData.key,!Store.setting(row.modelData.key))
                            }
                            IsleToolTip{visible:rowHover.hovered && !!(row.modelData.description||"");text:row.modelData.description || ""}
                            RowLayout {
                                id:rowContent;anchors.fill:parent;anchors.leftMargin:14;anchors.rightMargin:14;spacing:12
                                IsleText{text:row.modelData.label;Layout.fillWidth:true;elide:Text.ElideRight}
                                Loader {
                                    Layout.preferredWidth:row.isBool?44:row.modelData.kind==="number"?240:215
                                    Layout.preferredHeight:row.isBool?24:36
                                    sourceComponent:row.isBool?boolEditor:row.modelData.kind==="choice"?choiceEditor:row.modelData.kind==="number"?numberEditor:textEditor
                                    property var spec:row.modelData
                                }
                            }
                        }
                    }
                    Tile {
                        visible:Store.section==="Wallpaper";Layout.fillWidth:true;implicitHeight:56
                        border.color:wpHover.hovered?Store.accent:Store.colors.border
                        HoverHandler{id:wpHover}
                        MouseArea{anchors.fill:parent;cursorShape:Qt.PointingHandCursor;onClicked:{Store.closeSettings();Store.open("wallpaper")}}
                        RowLayout{anchors.fill:parent;anchors.leftMargin:14;anchors.rightMargin:14;spacing:10
                            IsleIcon{name:"wallpaper";color:Store.accent;Layout.preferredWidth:20;Layout.preferredHeight:20}
                            IsleText{text:"Wallpaper library";font.bold:true;Layout.fillWidth:true}
                            IsleIcon{name:"forward";color:Store.muted;Layout.preferredWidth:18;Layout.preferredHeight:18}
                        }
                    }
                    IsleButton {
                        visible:Store.section==="Notifications";text:"Test";iconName:"notifications";showText:true;subtle:true;hint:"Send test notification"
                        onClicked:Store.notify({id:-Date.now(),app:"gooba shell",summary:"Notification preview",body:"This is where notifications appear.",icon:"preferences-system",image:"",silent:false})
                    }
                    ColumnLayout {
                        visible:Store.section==="Advanced";Layout.fillWidth:true;spacing:10
                        UpdatePanel{Layout.fillWidth:true}
                        Tile {
                            Layout.fillWidth:true;implicitHeight:96
                            ColumnLayout{anchors.fill:parent;anchors.margins:14;spacing:8
                                IsleText{text:"Backup";font.pixelSize:15;font.bold:true}
                                RowLayout{Layout.fillWidth:true
                                    Field{id:configPath;Layout.fillWidth:true;placeholderText:"/home/you/isle-settings.json"}
                                    IsleButton{iconName:"save";text:"Export";showText:true;onClicked:Store.send({op:"export",value:configPath.text})}
                                    IsleButton{text:"Import";selected:true;onClicked:Store.send({op:"import",value:configPath.text})}
                                }
                            }
                        }
                        Tile {
                            Layout.fillWidth:true;implicitHeight:62
                            RowLayout{anchors.fill:parent;anchors.leftMargin:14;anchors.rightMargin:14;spacing:12
                                IsleText{text:"Restart shell";font.pixelSize:15;font.bold:true;Layout.fillWidth:true}
                                IsleButton{iconName:"reboot";text:Store.restarting?"Restarting…":"Restart";showText:true
                                    enabled:Store.connected&&!Store.replay.active&&!Store.replay.starting&&!Store.updates.busy&&!Store.restarting&&!Store.recording.active&&!Store.recording.stopping&&!Store.annotation&&!Store.displayPreview&&!Store.placementPending&&Object.keys(Store.settingsPending).length===0
                                    hint:"Reload interface and services without closing apps"
                                    onClicked:Store.restartShell()}
                            }
                        }
                        Tile {
                            id:resetCard
                            Layout.fillWidth:true;implicitHeight:62
                            RowLayout{anchors.fill:parent;anchors.leftMargin:14;anchors.rightMargin:14;spacing:10
                                IsleText{text:"Reset defaults";font.pixelSize:15;font.bold:true;Layout.fillWidth:true}
                                IsleButton{text:resetCard.confirmReset?"Confirm":"Reset";onClicked:{if(resetCard.confirmReset){Store.send({op:"reset"});resetCard.confirmReset=false}else resetCard.confirmReset=true}}
                                IsleButton{visible:resetCard.confirmReset;iconName:"close";subtle:true;hint:"Cancel";onClicked:resetCard.confirmReset=false}
                            }
                            property bool confirmReset:false
                        }
                        Tile {
                            Layout.fillWidth:true;implicitHeight:210
                            ColumnLayout{anchors.fill:parent;anchors.margins:14;spacing:6
                                RowLayout{Layout.fillWidth:true;IsleText{text:"Diagnostics";font.pixelSize:15;font.bold:true;Layout.fillWidth:true}IsleButton{iconName:"reboot";subtle:true;hint:"Refresh diagnostics";onClicked:Store.send({op:"doctor"})}}
                                IsleText{Layout.fillWidth:true;text:JSON.stringify(Store.diagnostics,null,2);font.family:"monospace";font.pixelSize:11;color:Store.muted;wrapMode:Text.WrapAnywhere;elide:Text.ElideNone}
                            }
                        }
                    }
                    IsleText{visible:Store.catalog.filter(row=>row.section===Store.section && ["appearance.mainIcon","appearance.font","appearance.iconTheme","appearance.cursorTheme"].indexOf(row.key)<0 && (root.filterText==="" || (row.label+" "+row.key+" "+(row.description || "")).toLowerCase().indexOf(root.filterText.toLowerCase())>=0)).length===0 && Store.section!=="Advanced";text:"No matching settings.";color:Store.muted;Layout.fillWidth:true}
                }
            }
            IsleText{visible:Store.settingsStatus!=="";text:Store.settingsStatus;color:Store.accent;Layout.fillWidth:true;wrapMode:Text.WordWrap;maximumLineCount:3}
            IsleText{visible:Store.message!=="";text:Store.message;color:Store.accent;Layout.fillWidth:true;wrapMode:Text.WordWrap;maximumLineCount:2}
        }
    }
    function sectionDescription(name) {
        for (let section of sections) if(section.name===name)return section.note;
        return "";
    }
    Component{id:securityPage;SecurityPanel{anchors.fill:parent}}
    Component{id:modulesPage;Modules{anchors.fill:parent}}
    Component{id:soundPage;Sound{anchors.fill:parent}}
    Component{id:displaysPage;Displays{anchors.fill:parent}}
    Component{id:appsPage;DefaultApps{anchors.fill:parent}}
    Component{id:devicesPage;Devices{anchors.fill:parent}}
    Component {
        id:boolEditor
        Item {
            id:pillWrap
            property var spec:parent.spec
            readonly property bool checked:!!Store.setting(spec.key)
            width:46;height:24
            SlimeToggle {
                anchors.centerIn:parent
                visible:Store.slimeTheme
                checked:pillWrap.checked
            }
            Rectangle {
                id:pill
                visible:!Store.slimeTheme
                anchors.centerIn:parent
                width:44;height:24;radius:12
                color:pillWrap.checked?Store.accent:Qt.alpha(Store.colors.border,.75)
                Behavior on color{ColorAnimation{duration:Store.motion?120:0}}
                Rectangle {
                    width:18;height:18;radius:9;y:3
                    x:pillWrap.checked?pill.width-width-3:3
                    color:pillWrap.checked?Store.colors.background:Store.ink
                    Behavior on x{NumberAnimation{duration:Store.motion?120:0;easing.type:Easing.OutCubic}}
                }
            }
        }
    }
    Component {
        id:choiceEditor
        IsleCombo {
            id:combo
            property var spec:parent.spec
            model:spec.options
            currentIndex:model.indexOf(Store.setting(spec.key))
            displayText:spec.optionLabels?(spec.optionLabels[currentText] || currentText):currentText
            onActivated:Store.set(spec.key,model[currentIndex])
            optionLabels:spec.optionLabels || ({})
            palette.button:Store.colors.card;palette.buttonText:Store.ink;palette.text:Store.ink;palette.base:Store.colors.card;palette.highlight:Store.accent
        }
    }
    Component {
        id:numberEditor
        RowLayout {
            id:editor;property var spec:parent.spec
            IsleText{text:Number(slider.value).toFixed(editor.spec.options[2]<1?2:0);Layout.preferredWidth:46;color:Store.accent}
            Range {
                id:slider;objectName:"setting-"+editor.spec.key
                Layout.fillWidth:true;from:editor.spec.options[0];to:editor.spec.options[1];stepSize:editor.spec.options[2]
                property bool dirty:false
                function commit(){if(!dirty)return;let next=Math.round(value*100)/100;saveDelay.stop();Store.set(editor.spec.key,next);dirty=false;}
                Binding{target:slider;property:"value";value:Store.setting(editor.spec.key);when:!slider.pressed&&!slider.dirty&&!Store.settingsPending[editor.spec.key];restoreMode:Binding.RestoreNone}
                onMoved:{dirty=true;if(!pressed)saveDelay.restart();}
                onPressedChanged:if(!pressed)commit()
                onActiveFocusChanged:if(!activeFocus&&!pressed)commit()
                Timer{id:saveDelay;interval:180;onTriggered:slider.commit()}
            }
        }
    }
    Component {
        id:textEditor
        Field {
            id:textField;property var spec:parent.spec
            objectName:"setting-"+spec.key
            property bool dirty:false
            onTextEdited:dirty=true
            Binding{target:textField;property:"text";value:String(Store.setting(textField.spec.key));when:!textField.activeFocus&&!textField.dirty&&!Store.settingsPending[textField.spec.key];restoreMode:Binding.RestoreNone}
            onEditingFinished:{let next=text;if(dirty&&next!==Store.setting(spec.key))Store.set(spec.key,next);dirty=false;}
        }
    }
}

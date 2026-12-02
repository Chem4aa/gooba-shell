import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic

Item {
    id: root
    property string filterText: ""
    readonly property var sections: [
        {name:"Island", icon:"home", note:"Position and behavior"},
        {name:"Displays", icon:"monitor", note:"Drag displays to arrange your desktop; choose resolution, refresh rate, scale, and orientation."},
        {name:"Appearance", icon:"wallpaper", note:"Color, glass and motion"},
        {name:"Dashboard", icon:"modules", note:"Home and bar layouts"},
        {name:"Bar", icon:"clock", note:"Workspace and status items"},
        {name:"Sound", icon:"volume", note:"Outputs and microphones"},
        {name:"Devices", icon:"network", note:"Wi-Fi and Bluetooth"},
        {name:"Dock", icon:"modules", note:"A floating bottom dock for your favorite and running apps."},
        {name:"Special workspaces", icon:"windows", note:"Organize apps in overlay workspaces without leaving your current desktop."},
        {name:"Shortcuts",icon:"keyboard",note:"View, change, and reset desktop shortcuts, including special workspaces."},
        {name:"Weather",icon:"weather",note:"Location and temperature preferences."},
        {name:"Keyboard", icon:"keyboard", note:"Choose layouts, layout switching, and held-key behavior."},
        {name:"Mouse & touchpad", icon:"mouse", note:"Adjust pointer movement, scrolling, buttons, and touchpad gestures."},
        {name:"Windows", icon:"windows", note:"Set application-window gaps, desktop margins, borders, and corners."},
        {name:"Default apps", icon:"modules", note:"Super keyboard shortcuts"},
        {name:"Wallpaper", icon:"wallpaper", note:"Video and color source"},
        {name:"Search", icon:"search", note:"Providers and results"},
        {name:"Notifications", icon:"notifications", note:"History and focus"},
        {name:"Game mode", icon:"cpu", note:"Pause wallpapers and visualizer, reduce polling, and disable compositor effects. Turning this off restores previous effects."},
        {name:"Session", icon:"session", note:"Lock and power timers"},
        {name:"Security",icon:"lock",note:"Manual threat scans and security configuration checks. No background monitoring."},
        {name:"Advanced", icon:"settings", note:"Backup and diagnostics"}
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
        anchors.fill:parent; anchors.margins:22; spacing:22
        ColumnLayout {
            Layout.preferredWidth:218; Layout.minimumWidth:190; Layout.maximumWidth:250
            Layout.fillHeight:true; spacing:14
            ColumnLayout {
                Layout.fillWidth:true; spacing:3
                IsleIcon{name:"isle";color:Store.accent;Layout.preferredWidth:42;Layout.preferredHeight:42}
                IsleText{text:"GOOBA SHELL";font.pixelSize:11;font.bold:true;color:Store.accent}
                IsleText{text:"Settings";font.pixelSize:27;font.bold:true}
                IsleText{text:"Shape your desktop";font.pixelSize:12;color:Store.muted}
            }
            Field { id:search;Layout.fillWidth:true;placeholderText:"Find a setting…";onTextChanged:{root.filterText=text;if(text && !root.matches(Store.section)){let match=root.sections.find(s=>root.matches(s.name));if(match)root.selectPage(match.name);}} }
            ScrollView {
                id:navScroll;Layout.fillWidth:true;Layout.fillHeight:true;clip:true;contentWidth:availableWidth
                ColumnLayout {
                    width:navScroll.availableWidth;spacing:5
            Repeater {
                model:root.groups.filter(g=>g.pages.some(p=>root.matches(p)))
                delegate:IsleButton {
                    required property var modelData
                    Layout.fillWidth:true;implicitHeight:42
                    iconName:modelData.icon;iconSize:19
                    text:modelData.name;showText:true;alignLeft:true;hint:modelData.pages.join(" · ")
                    selected:root.activeGroup.name===modelData.name;subtle:true
                    onClicked:root.selectPage(modelData.pages.find(p=>root.matches(p))||modelData.pages[0])
                }
            }
                }
            }
            Tile {
                Layout.fillWidth:true;implicitHeight:58
                RowLayout{anchors.fill:parent;anchors.margins:10;spacing:9
                    Rectangle{width:9;height:9;radius:5;color:Store.connected?"#74d7a0":"#e6aa68"}
                    ColumnLayout{spacing:1;Layout.fillWidth:true
                        IsleText{text:Store.connected?"Services connected":"Connecting…";font.pixelSize:11;font.bold:true}
                        IsleText{text:"Wallpaper colors active";font.pixelSize:10;color:Store.muted}
                    }
                }
            }
        }
        Rectangle{Layout.fillHeight:true;width:1;color:Store.colors.border}
        ColumnLayout {
            Layout.fillWidth:true;Layout.fillHeight:true;spacing:14
            RowLayout {
                Layout.fillWidth:true;spacing:12
                ColumnLayout{Layout.fillWidth:true;spacing:2
                    IsleText{text:Store.section;font.pixelSize:23;font.bold:true}
                    IsleText{text:root.sectionDescription(Store.section);font.pixelSize:12;color:Store.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
                }
                IsleButton{iconName:"close";hint:"Close settings";subtle:true;onClicked:Store.closeSettings()}
            }
            Flow {
                Layout.fillWidth:true;spacing:6
                Repeater{model:root.activeGroup.pages.filter(p=>root.matches(p))
                    IsleButton{required property string modelData;text:modelData;showText:true;subtle:true;selected:Store.section===modelData;onClicked:root.selectPage(modelData)}
                }
            }
            RowLayout {
                visible:Store.displayPreview!==null;Layout.fillWidth:true
                IsleText {Layout.fillWidth:true;text:"Keep this display layout? " + Math.max(0,Math.ceil((Store.displayPreview ? Store.displayPreview.deadline : 0)-Store.displayNow)) + "s";color:Store.accent}
                IsleButton{text:"Revert";showText:true;onClicked:Store.send({op:"displays-revert"})}
                IsleButton{text:"Keep";showText:true;onClicked:Store.send({op:"displays-keep"})}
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
                    width:scroll.availableWidth;spacing:8
                    Loader{active:Store.section==="Appearance";visible:active;Layout.fillWidth:true;source:"AppearanceAssets.qml"}
                    Loader{active:Store.section==="Shortcuts";visible:active;Layout.fillWidth:true;source:"Shortcuts.qml"}
                    Loader{active:Store.section==="Dock";visible:active;Layout.fillWidth:true;source:"DockSettings.qml"}
                    IsleButton{visible:Store.section==="Special workspaces";text:"Open workspace panel";iconName:"windows";showText:true;onClicked:{Store.closeSettings();Store.open("specials")}}
                    Repeater {
                        model:Store.catalog.filter(row=>row.section===Store.section && ["appearance.font","appearance.iconTheme","appearance.cursorTheme"].indexOf(row.key)<0 && (root.filterText==="" || (row.label+" "+row.key+" "+(row.description || "")).toLowerCase().indexOf(root.filterText.toLowerCase())>=0))
                        delegate:Tile {
                            id:row;required property var modelData
                            Layout.fillWidth:true;implicitHeight:Math.max(78,rowContent.implicitHeight+26)
                            enabled:(modelData.key!=="notifications.monitor" || Store.config.notifications.monitorMode==="main") && (modelData.key!=="island.width" || Store.config.bar.widthMode==="fixed") && (["notifications.x","notifications.y"].indexOf(modelData.key)<0 || Store.config.notifications.position==="custom")
                            opacity:enabled?1:.45
                            RowLayout {
                                id:rowContent;anchors.fill:parent;anchors.margins:13;spacing:12
                                ColumnLayout{Layout.fillWidth:true;spacing:2
                                    IsleText{text:row.modelData.label;Layout.fillWidth:true;wrapMode:Text.WordWrap;elide:Text.ElideNone}
                                    IsleText{text:row.modelData.description || "";Layout.fillWidth:true;visible:text!=="";font.pixelSize:10;color:Store.muted;wrapMode:Text.WordWrap}
                                }
                                Loader {
                                    Layout.preferredWidth:row.modelData.kind==="bool"?68:row.modelData.kind==="number"?250:220
                                    Layout.preferredHeight:42
                                    sourceComponent:row.modelData.kind==="bool"?boolEditor:row.modelData.kind==="choice"?choiceEditor:row.modelData.kind==="number"?numberEditor:textEditor
                                    property var spec:row.modelData
                                }
                            }
                        }
                    }
                    Tile {
                        visible:Store.section==="Wallpaper";Layout.fillWidth:true;implicitHeight:92
                        RowLayout{anchors.fill:parent;anchors.margins:14;spacing:12
                            ColumnLayout{Layout.fillWidth:true;spacing:2
                                IsleText{text:"Wallpaper library";font.pixelSize:15;font.bold:true}
                                IsleText{text:"Choose an image or video and assign it to a monitor.";font.pixelSize:11;color:Store.muted}
                            }
                            IsleButton{text:"Choose wallpaper";selected:true;onClicked:{Store.closeSettings();Store.open("wallpaper")}}
                        }
                    }
                    IsleButton {
                        visible:Store.section==="Notifications";text:"Preview notification";iconName:"notifications";showText:true
                        onClicked:Store.notify({id:-Date.now(),app:"gooba shell",summary:"Notification preview",body:"This is where your notifications will appear.",icon:"preferences-system",image:"",silent:false})
                    }
                    ColumnLayout {
                        visible:Store.section==="Advanced";Layout.fillWidth:true;spacing:12
                        UpdatePanel{Layout.fillWidth:true}
                        Tile {
                            Layout.fillWidth:true;implicitHeight:148
                            ColumnLayout{anchors.fill:parent;anchors.margins:16;spacing:10
                                IsleText{text:"Configuration backup";font.pixelSize:17;font.bold:true}
                                IsleText{text:"Export a copy of your settings or restore one from a file.";font.pixelSize:11;color:Store.muted}
                                RowLayout{Layout.fillWidth:true
                                    Field{id:configPath;Layout.fillWidth:true;placeholderText:"/home/you/isle-settings.json"}
                                    IsleButton{text:"Export";onClicked:Store.send({op:"export",value:configPath.text})}
                                    IsleButton{text:"Import";selected:true;onClicked:Store.send({op:"import",value:configPath.text})}
                                }
                            }
                        }
                        Tile {
                            Layout.fillWidth:true;implicitHeight:100
                            RowLayout{anchors.fill:parent;anchors.margins:16;spacing:12
                                ColumnLayout{Layout.fillWidth:true
                                    IsleText{text:"Restart Gooba Shell";font.pixelSize:17;font.bold:true}
                                    IsleText{text:"Reload the interface and services. Note drafts and settings are preserved; your apps stay open.";Layout.fillWidth:true;wrapMode:Text.WordWrap;color:Store.muted;font.pixelSize:11}
                                }
                                IsleButton{iconName:"reboot";text:Store.restarting?"Restarting…":"Restart shell";showText:true
                                    enabled:Store.connected&&!Store.updates.busy&&!Store.restarting&&!Store.recording.active&&!Store.recording.stopping&&!Store.annotation&&!Store.displayPreview&&!Store.placementPending&&Object.keys(Store.settingsPending).length===0
                                    hint:"Finish active captures, recordings or pending settings changes first."
                                    onClicked:Store.restartShell()}
                            }
                        }
                        Tile {
                            id:resetCard
                            Layout.fillWidth:true;implicitHeight:90
                            RowLayout{anchors.fill:parent;anchors.margins:16;spacing:12
                                ColumnLayout{Layout.fillWidth:true;spacing:3
                                    IsleText{text:"Reset configuration";font.pixelSize:15;font.bold:true}
                                    IsleText{text:"Return all preferences to their defaults.";font.pixelSize:11;color:Store.muted}
                                }
                                IsleButton{text:resetCard.confirmReset?"Confirm reset":"Reset…";onClicked:{if(resetCard.confirmReset){Store.send({op:"reset"});resetCard.confirmReset=false}else resetCard.confirmReset=true}}
                                IsleButton{visible:resetCard.confirmReset;text:"Cancel";subtle:true;onClicked:resetCard.confirmReset=false}
                            }
                            property bool confirmReset:false
                        }
                        Tile {
                            Layout.fillWidth:true;implicitHeight:220
                            ColumnLayout{anchors.fill:parent;anchors.margins:16;spacing:8
                                RowLayout{Layout.fillWidth:true;IsleText{text:"Diagnostics";font.pixelSize:17;font.bold:true;Layout.fillWidth:true}IsleButton{text:"Refresh";onClicked:Store.send({op:"doctor"})}}
                                IsleText{Layout.fillWidth:true;text:JSON.stringify(Store.diagnostics,null,2);font.family:"monospace";font.pixelSize:11;color:Store.muted;wrapMode:Text.WrapAnywhere;elide:Text.ElideNone}
                            }
                        }
                    }
                    IsleText{visible:Store.catalog.filter(row=>row.section===Store.section && ["appearance.font","appearance.iconTheme","appearance.cursorTheme"].indexOf(row.key)<0 && (root.filterText==="" || (row.label+" "+row.key+" "+(row.description || "")).toLowerCase().indexOf(root.filterText.toLowerCase())>=0)).length===0 && Store.section!=="Advanced";text:"No settings match this search.";color:Store.muted;Layout.fillWidth:true}
                }
            }
            IsleText{visible:Store.settingsStatus!=="";text:Store.settingsStatus;color:Store.accent;Layout.fillWidth:true;wrapMode:Text.WordWrap;maximumLineCount:3}
            IsleText{visible:Store.message!=="";text:Store.message;color:Store.accent;Layout.fillWidth:true;wrapMode:Text.WordWrap;maximumLineCount:2}
        }
    }
    function sectionDescription(name) {
        for (let section of sections) if(section.name===name)return section.note;
        return "Configure the island and its services.";
    }
    Component{id:securityPage;SecurityPanel{anchors.fill:parent}}
    Component{id:modulesPage;Modules{anchors.fill:parent}}
    Component{id:soundPage;Sound{anchors.fill:parent}}
    Component{id:displaysPage;Displays{anchors.fill:parent}}
    Component{id:appsPage;DefaultApps{anchors.fill:parent}}
    Component{id:devicesPage;Devices{anchors.fill:parent}}
    Component{id:boolEditor;IsleButton{enabled:!Store.settingsPending[parent.spec.key];text:Store.setting(parent.spec.key)?"On":"Off";selected:Store.setting(parent.spec.key);onClicked:Store.set(parent.spec.key,!Store.setting(parent.spec.key))}}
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

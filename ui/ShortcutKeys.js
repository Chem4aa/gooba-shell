.pragma library
function fromEvent(e) {
 if([Qt.Key_Control,Qt.Key_Shift,Qt.Key_Alt,Qt.Key_Meta,Qt.Key_AltGr].indexOf(e.key)>=0 || e.isAutoRepeat)return "";
 let mods=[];
 if(e.modifiers&Qt.MetaModifier)mods.push("SUPER");
 if(e.modifiers&Qt.ControlModifier)mods.push("CTRL");
 if(e.modifiers&Qt.AltModifier)mods.push("ALT");
 if(e.modifiers&Qt.ShiftModifier)mods.push("SHIFT");
 let names={};names[Qt.Key_Return]="Return";names[Qt.Key_Enter]="KP_Enter";names[Qt.Key_Tab]="Tab";names[Qt.Key_Backtab]="Tab";names[Qt.Key_Space]="space";names[Qt.Key_Backspace]="BackSpace";names[Qt.Key_Delete]="Delete";names[Qt.Key_Insert]="Insert";names[Qt.Key_Home]="Home";names[Qt.Key_End]="End";names[Qt.Key_PageUp]="Page_Up";names[Qt.Key_PageDown]="Page_Down";names[Qt.Key_Left]="Left";names[Qt.Key_Right]="Right";names[Qt.Key_Up]="Up";names[Qt.Key_Down]="Down";names[Qt.Key_Print]="Print";
 let key=names[e.key];
 if(!key && e.key>=Qt.Key_F1 && e.key<=Qt.Key_F35)key="F"+(e.key-Qt.Key_F1+1);
 if(!key && ((e.key>=Qt.Key_A && e.key<=Qt.Key_Z) || (e.key>=Qt.Key_0 && e.key<=Qt.Key_9)))key=String.fromCharCode(e.key);
 if(!key && e.nativeScanCode>0)key="code:"+e.nativeScanCode;
 if(!key)return "";
 mods.push(key);return mods.join(" + ");
}

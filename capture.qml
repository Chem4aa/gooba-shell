import QtQuick
import Quickshell
import "ui"
ShellRoot {
    FrozenCapture {
        capture:({monitors:JSON.parse(Quickshell.env("ISLE_CAPTURE_MONITORS") || "[]"),x:Number(Quickshell.env("ISLE_CAPTURE_X")),y:Number(Quickshell.env("ISLE_CAPTURE_Y")),image:Quickshell.env("ISLE_CAPTURE_IMAGE"),ready:Quickshell.env("ISLE_CAPTURE_READY")})
        onExpired:Qt.quit()
    }
}

import QtQuick
import QtQuick.Shapes
Item {
    id: root
    property string name: "home"
    property color color: Store.ink
    implicitWidth: 24; implicitHeight: 24
    // Original symbolic paths: rounded silhouettes, a consistent 24-unit grid.
    readonly property var paths: ({
        folder:"M3 7 V6 Q3 4 5 4 H10 L13 7 H19 Q21 7 21 9 V18 Q21 20 19 20 H5 Q3 20 3 18 Z M3 9 H21",
        file:"M6 3 H14 L20 9 V19 Q20 21 18 21 H6 Q4 21 4 19 V5 Q4 3 6 3 Z M14 3 V9 H20 M8 13 H16 M8 17 H14",
        disk:"M4 6 Q4 4 6 4 H18 Q20 4 20 6 V18 Q20 20 18 20 H6 Q4 20 4 18 Z M4 14 H20 M8 17 H8.01 M12 17 H16",
        trash:"M4 6 H20 M9 6 V3 H15 V6 M6 6 L7 20 H17 L18 6 M10 10 V16 M14 10 V16",
        copy:"M8 8 H20 V21 H8 Z M16 8 V3 H3 V16 H8",
        cut:"M9 9 L20 20 M9 15 L20 4 M9 7 A3 3 0 1 1 3 7 A3 3 0 1 1 9 7 M9 17 A3 3 0 1 1 3 17 A3 3 0 1 1 9 17",
        paste:"M8 5 H5 Q3 5 3 7 V20 H21 V7 Q21 5 19 5 H16 M8 3 H16 V8 H8 Z M8 12 H16 M8 16 H14",
        back:"M15 5 L8 12 L15 19",
        forward:"M9 5 L16 12 L9 19",
        up:"M5 15 L12 8 L19 15",
        plus:"M12 4 V20 M4 12 H20",
        list:"M4 5 H5 M9 5 H21 M4 12 H5 M9 12 H21 M4 19 H5 M9 19 H21",
        split:"M5 3 H19 Q21 3 21 5 V19 Q21 21 19 21 H5 Q3 21 3 19 V5 Q3 3 5 3 Z M12 3 V21",
        terminal:"M4 6 H20 Q22 6 22 8 V18 Q22 20 20 20 H4 Q2 20 2 18 V8 Q2 6 4 6 Z M6 10 L9 13 L6 16 M12 16 H17",
        info:"M12 7 H12.01 M12 11 V17 M21 12 A9 9 0 1 1 3 12 A9 9 0 1 1 21 12",
        star:"M12 3 L15 9 L22 10 L17 15 L18 22 L12 18 L6 22 L7 15 L2 10 L9 9 Z",
        weather:"M7 16 A4 4 0 1 1 8 8 A6 6 0 0 1 19 10 A3 3 0 1 1 19 16 Z M7 20 H17",
        logout:"M10 3 H5 Q3 3 3 5 V19 Q3 21 5 21 H10 M9 12 H21 M17 8 L21 12 L17 16",
        hibernate:"M12 3 V21 M4 7 L20 17 M4 17 L20 7 M9 5 L12 8 L15 5 M9 19 L12 16 L15 19",
        record:"M20 12 A8 8 0 1 1 4 12 A8 8 0 1 1 20 12 M16 12 A4 4 0 1 1 8 12 A4 4 0 1 1 16 12",
        save:"M5 3 H16 L21 8 V19 Q21 21 19 21 H5 Q3 21 3 19 V5 Q3 3 5 3 Z M8 3 V9 H16 V3 M7 21 V14 H17 V21",
        stop:"M7 5 H17 Q19 5 19 7 V17 Q19 19 17 19 H7 Q5 19 5 17 V7 Q5 5 7 5 Z",
        camera:"M4 7 H7 L9 4 H15 L17 7 H20 Q22 7 22 9 V18 Q22 20 20 20 H4 Q2 20 2 18 V9 Q2 7 4 7 Z M16 13 A4 4 0 1 1 8 13 A4 4 0 1 1 16 13",
        keyboard:"M4 5 H20 Q22 5 22 7 V17 Q22 19 20 19 H4 Q2 19 2 17 V7 Q2 5 4 5 Z M6 9 H6.01 M10 9 H10.01 M14 9 H14.01 M18 9 H18.01 M6 13 H6.01 M10 13 H10.01 M14 13 H14.01 M18 13 H18.01 M8 16 H16",
        mouse:"M6 8 A6 6 0 0 1 18 8 V16 A6 6 0 0 1 6 16 Z M12 3 V10 M6 11 H18",
        windows:"M5 3 H19 Q21 3 21 5 V19 Q21 21 19 21 H5 Q3 21 3 19 V5 Q3 3 5 3 Z M3 8 H21 M12 8 V21",
        tasks:"M4 4 H20 Q22 4 22 6 V18 Q22 20 20 20 H4 Q2 20 2 18 V6 Q2 4 4 4 Z M5 13 H8 L10 8 L14 17 L16 12 H19",
        lock:"M6 10 H18 Q20 10 20 12 V19 Q20 21 18 21 H6 Q4 21 4 19 V12 Q4 10 6 10 Z M8 10 V6 A4 4 0 0 1 16 6 V10 M12 15 V17",
        reboot:"M20 9 A8 8 0 1 0 20 15 M20 3 V9 H14",
        suspend:"M20 15 A9 9 0 0 1 9 3 A8 8 0 0 0 20 15 Z",
        isle:"M3 17 C3 11 7 8 12 8 C17 8 21 11 21 17 Q21 21 17 21 H7 Q3 21 3 17 Z M8 8 L6 4 M7 2.7 A1.7 1.7 0 1 1 3.6 2.7 A1.7 1.7 0 1 1 7 2.7 M6.5 13 H10.5 V16 Q8.5 18 6.5 16 Z M13.5 13 H17.5 V16 Q15.5 18 13.5 16 Z M10.5 14 Q12 13 13.5 14",
        home:"M3 10 L12 3 L21 10 M5 9 V19 Q5 21 7 21 H10 V14 H14 V21 H17 Q19 21 19 19 V9",
        modules:"M5 3 H9 Q10 3 10 5 V9 Q10 10 9 10 H5 Q3 10 3 9 V5 Q3 3 5 3 Z M15 3 H19 Q21 3 21 5 V9 Q21 10 19 10 H15 Q14 10 14 9 V5 Q14 3 15 3 Z M5 14 H9 Q10 14 10 15 V19 Q10 21 9 21 H5 Q3 21 3 19 V15 Q3 14 5 14 Z M15 14 H19 Q21 14 21 15 V19 Q21 21 19 21 H15 Q14 21 14 19 V15 Q14 14 15 14 Z",
        wallpaper:"M5 4 H19 Q21 4 21 6 V18 Q21 20 19 20 H5 Q3 20 3 18 V6 Q3 4 5 4 Z M4 17 L10 11 L15 16 L18 13 L21 16 M8 8 H8.01",
        settings:"M4 6 H7 M13 6 H20 M4 12 H13 M19 12 H20 M4 18 H5 M11 18 H20 M13 6 A3 3 0 1 1 7 6 A3 3 0 1 1 13 6 M19 12 A3 3 0 1 1 13 12 A3 3 0 1 1 19 12 M11 18 A3 3 0 1 1 5 18 A3 3 0 1 1 11 18",
        notifications:"M6 10 Q6 4 12 4 Q18 4 18 10 V15 L20 18 H4 L6 15 Z M10 21 H14 M12 2 V4",
        session:"M12 2 V11 M6 5 A9 9 0 1 0 18 5",
        search:"M17 10 A7 7 0 1 1 3 10 A7 7 0 1 1 17 10 M15 15 L21 21",
        media:"M9 18 V5 L20 3 V16 M9 18 A3 2 0 1 1 3 18 A3 2 0 1 1 9 18 M20 16 A3 2 0 1 1 14 16 A3 2 0 1 1 20 16",
        network:"M3 8 Q12 1 21 8 M6 12 Q12 7 18 12 M9 16 Q12 13 15 16 M12 20 H12.01",
        microphone:"M9 5 A3 3 0 0 1 15 5 V12 A3 3 0 0 1 9 12 Z M6 11 V12 A6 6 0 0 0 18 12 V11 M12 18 V22 M8 22 H16",
        volume:"M3 9 H7 L12 5 V19 L7 15 H3 Z M16 8 Q20 12 16 16 M19 5 Q25 12 19 19",
        battery:"M4 6 H17 Q19 6 19 8 V16 Q19 18 17 18 H4 Q2 18 2 16 V8 Q2 6 4 6 Z M22 10 V14 M6 10 V14 M10 10 V14 M14 10 V14",
        cpu:"M7 6 H17 Q18 6 18 7 V17 Q18 18 17 18 H7 Q6 18 6 17 V7 Q6 6 7 6 Z M10 10 H14 V14 H10 Z M9 3 V6 M15 3 V6 M9 18 V21 M15 18 V21 M3 9 H6 M3 15 H6 M18 9 H21 M18 15 H21",
        memory:"M4 6 H20 Q22 6 22 8 V16 H2 V8 Q2 6 4 6 Z M6 10 V12 M11 10 V12 M16 10 V12 M5 16 V19 M9 16 V19 M15 16 V19 M19 16 V19",
        gpu:"M2 5 V21 M2 7 H19 Q21 7 21 9 V17 H2 M15 12 A3 3 0 1 1 9 12 A3 3 0 1 1 15 12 M6 17 V20 H17 V17",
        monitor:"M4 3 H20 Q22 3 22 5 V15 Q22 17 20 17 H4 Q2 17 2 15 V5 Q2 3 4 3 Z M12 17 V21 M7 21 H17",
        bluetooth:"M8 7 L17 16 L12 21 V3 L17 8 L8 17",
        close:"M6 6 L18 18 M18 6 L6 18",
        clock:"M21 12 A9 9 0 1 1 3 12 A9 9 0 1 1 21 12 M12 6 V12 L16 14",
        play:"M8 5 Q7 4.5 7 6 V18 Q7 19.5 8 19 L19 12.8 Q20 12 19 11.2 Z",
        pause:"M8 5 V19 M16 5 V19",
        previous:"M5 5 V19 M19 5 L8 12 L19 19 Z",
        next:"M19 5 V19 M5 5 L16 12 L5 19 Z",
        calculator:"M7 2 H17 Q19 2 19 4 V20 Q19 22 17 22 H7 Q5 22 5 20 V4 Q5 2 7 2 Z M9 6 H15 M9 11 H9.01 M15 11 H15.01 M9 15 H9.01 M15 15 H15.01 M9 19 H9.01 M15 19 H15.01",
        edit:"M4 16 L15 5 Q17 3 19 5 Q21 7 19 9 L8 20 L3 21 Z M14 6 L18 10",
        action:"M13 2 L5 13 H11 L10 22 L20 9 H14 Z",
        gamepad:"M6 8 H18 Q21 8 21.5 11 L22 15 Q22 18 19.5 18 Q18 18 17 16.5 L15.5 15 H8.5 L7 16.5 Q6 18 4.5 18 Q2 18 2 15 L2.5 11 Q3 8 6 8 Z M7 11.5 V14.5 M5.5 13 H8.5 M15.5 12 H15.51 M17.5 13.5 H17.51"
    })
    Item {
        width:24; height:24; anchors.centerIn:parent
        scale:Math.min(root.width,root.height)/24
        Shape {
            anchors.fill:parent
            preferredRendererType:Shape.CurveRenderer
            ShapePath {
                strokeColor:root.color;strokeWidth:1.9;fillColor:"transparent"
                capStyle:ShapePath.RoundCap;joinStyle:ShapePath.RoundJoin
                PathSvg { path:root.paths[root.name] || root.paths.modules }
            }
        }
    }
}

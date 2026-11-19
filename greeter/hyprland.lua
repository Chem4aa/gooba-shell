hl.monitor({output="",mode="preferred",position="auto",scale=1})
hl.config({misc={disable_hyprland_logo=true,disable_splash_rendering=true},animations={enabled=false},input={kb_layout="us,latam",kb_options="grp:alt_shift_toggle"}})
hl.on("hyprland.start",function()hl.exec_cmd("/usr/bin/quickshell -p /usr/local/share/gooba-greeter/login.qml")end)

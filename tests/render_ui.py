"""Render actual Qt Quick components offscreen; does not emulate Wayland services."""
import os,sys
os.environ.setdefault('QT_QPA_PLATFORM','offscreen')
os.environ.setdefault('QT_QUICK_BACKEND','software')
from pathlib import Path
from PySide6.QtCore import QUrl,QTimer,qInstallMessageHandler
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest
from PySide6.QtQuick import QQuickWindow
app=QGuiApplication(sys.argv)
errors=[]
def message(kind,context,text):
    if any(t in text for t in ('ReferenceError','TypeError','is not a type','unavailable','Cannot assign','Binding loop','Unable to assign','Error:','cannot override FINAL')): errors.append(text)
    print(text,file=sys.stderr)
qInstallMessageHandler(message)
engine=QQmlApplicationEngine();engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name('Preview.qml').resolve())))
if not engine.rootObjects():sys.exit(1)
window=engine.rootObjects()[0]
out=Path(sys.argv[1] if len(sys.argv)>1 else '/tmp/isle-preview');out.mkdir(parents=True,exist_ok=True)
steps=[('home',lambda:window.showPanel('home')),('settings',lambda:window.section('Island')),('appearance',lambda:window.section('Appearance')),('modules',lambda:window.showPanel('modules')),('search',lambda:window.showPanel('search')),('wallpaper',lambda:window.showPanel('wallpaper')),('devices',lambda:window.showPanel('devices')),('calendar',lambda:window.showPanel('calendar')),('notifications',lambda:window.showPanel('notifications')),('session',lambda:window.showPanel('session')),('bar',lambda:window.showBar()),('left',lambda:(window.setEdge('left'),window.showPanel('home'))),('left-bar',lambda:window.showBar()),('bottom',lambda:(window.setEdge('bottom'),window.showPanel('home'))),('right',lambda:(window.setEdge('right'),window.showPanel('home')))]
def step(i=0):
    if i>=len(steps):
        print(f'Rendered {len(steps)} views; {len(errors)} errors');app.exit(bool(errors));return
    name,action=steps[i];action()
    def capture():
        window.grabWindow().save(str(out/(name+'.png')))
        step(i+1)
    QTimer.singleShot(300,capture)
QTimer.singleShot(400,step)
sys.exit(app.exec())

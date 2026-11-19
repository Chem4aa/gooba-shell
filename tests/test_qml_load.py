"""Load the UI through Quickshell's scanner, without desktop services."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]


@unittest.skipUnless(shutil.which('quickshell'), 'Quickshell is required')
class QmlLoadTests(unittest.TestCase):
    def test_settings_floating_window_loads(self):
        with tempfile.TemporaryDirectory(prefix='isle-settings-check-') as directory:
            root = Path(directory)
            shutil.copytree(ROOT / 'ui', root / 'ui')
            harness = root / 'check.qml'
            harness.write_text('''import QtQuick
import Quickshell
import "ui"
ShellRoot {
    FloatingWindow {
        visible: Store.settingsOpen; implicitWidth: 1080; implicitHeight: 760; title: "gooba shell Settings"
        Rectangle { anchors.fill: parent; color: "#171820"; Settings { anchors.fill: parent } }
    }
    Component.onCompleted: {
        Store.connected = true; Store.section = "Appearance"; Store.open("settings")
        if (!Store.settingsOpen || Store.expanded) console.error("SETTINGS_ROUTING_FAILED")
    }
    Timer { interval: 250; running: true; onTriggered: Store.section = "Dashboard" }
    Timer { interval: 700; running: true; onTriggered: Qt.quit() }
}
''')
            env = dict(os.environ, QT_QPA_PLATFORM='offscreen',
                       QT_QUICK_BACKEND='software', XDG_RUNTIME_DIR=directory,
                       XDG_CACHE_HOME=directory + '/cache',
                       XDG_CONFIG_HOME=directory + '/config',
                       DBUS_SESSION_BUS_ADDRESS='unix:path=' + directory + '/no-bus')
            env.pop('WAYLAND_DISPLAY', None)
            result = subprocess.run(
                ['quickshell', '--no-color', '-p', str(harness)], env=env,
                capture_output=True, text=True, timeout=15)
            output = result.stdout + result.stderr
            self.assertEqual(result.returncode, 0, output)
            self.assertIn('Configuration Loaded', output)
            self.assertNotIn('Failed to load configuration', output)
            self.assertNotIn('ReferenceError', output)
            self.assertNotIn('TypeError', output)
            self.assertNotIn('SETTINGS_ROUTING_FAILED', output)

    def test_directory_import_loads_island(self):
        with tempfile.TemporaryDirectory(prefix='isle-qml-check-') as directory:
            root = Path(directory)
            shutil.copytree(ROOT / 'ui', root / 'ui')
            harness = root / 'check.qml'
            harness.write_text('''import QtQuick
import Quickshell
import "ui"
ShellRoot {
    Island { width: 1920; height: 1080 }
    Timer { interval: 500; running: true; onTriggered: Qt.quit() }
}
''')
            env = dict(os.environ, QT_QPA_PLATFORM='offscreen',
                       QT_QUICK_BACKEND='software', XDG_RUNTIME_DIR=directory,
                       XDG_CACHE_HOME=directory + '/cache',
                       XDG_CONFIG_HOME=directory + '/config',
                       DBUS_SESSION_BUS_ADDRESS='unix:path=' + directory + '/no-bus')
            env.pop('WAYLAND_DISPLAY', None)
            result = subprocess.run(
                ['quickshell', '--no-color', '-p', str(harness)], env=env,
                capture_output=True, text=True, timeout=15)
            output = result.stdout + result.stderr
            self.assertEqual(result.returncode, 0, output)
            self.assertIn('Configuration Loaded', output)
            self.assertNotIn('Failed to load configuration', output)

    def test_wallpaper_panel_and_picker_load(self):
        with tempfile.TemporaryDirectory(prefix='isle-wallpaper-check-') as directory:
            root = Path(directory)
            shutil.copytree(ROOT / 'ui', root / 'ui')
            harness = root / 'check.qml'
            harness.write_text('''import QtQuick
import QtQuick.Window
import Quickshell
import "ui"
Window {
    width: 900; height: 650; visible: true
    Island { anchors.fill: parent }
    Component.onCompleted: {
        Store.connected = true
        Store.state = Object.assign({}, Store.state, {monitors:[{name:"DP-1"}]})
        Store.open("wallpaper")
    }
    Timer { interval: 500; running: true; onTriggered: Qt.quit() }
}
''')
            env = dict(os.environ, QT_QPA_PLATFORM='offscreen',
                       QT_QUICK_BACKEND='software', XDG_RUNTIME_DIR=directory,
                       XDG_CACHE_HOME=directory + '/cache',
                       XDG_CONFIG_HOME=directory + '/config',
                       DBUS_SESSION_BUS_ADDRESS='unix:path=' + directory + '/no-bus')
            env.pop('WAYLAND_DISPLAY', None)
            result = subprocess.run(
                ['quickshell', '--no-color', '-p', str(harness)], env=env,
                capture_output=True, text=True, timeout=15)
            output = result.stdout + result.stderr
            self.assertEqual(result.returncode, 0, output)
            self.assertIn('Configuration Loaded', output)
            self.assertNotIn('Failed to load configuration', output)


if __name__ == '__main__':
    unittest.main()

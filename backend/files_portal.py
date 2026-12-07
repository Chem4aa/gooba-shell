#!/usr/bin/env python3
"""D-Bus services for Gooba Files:
- org.freedesktop.impl.portal.FileChooser (org.freedesktop.impl.portal.desktop.gooba)
- org.freedesktop.FileManager1 (ShowFolders, ShowItems, ShowItemProperties)
"""
import argparse, json, os, subprocess, sys, tempfile, threading
from pathlib import Path
from urllib.parse import unquote, urlsplit
import gi
gi.require_version('Gio', '2.0')
from gi.repository import Gio, GLib

ROOT = Path(__file__).resolve().parents[1]

PORTAL_XML = '''
<node>
  <interface name="org.freedesktop.impl.portal.FileChooser">
    <method name="OpenFile">
      <arg type="o" name="handle" direction="in"/>
      <arg type="s" name="app_id" direction="in"/>
      <arg type="s" name="parent_window" direction="in"/>
      <arg type="s" name="title" direction="in"/>
      <arg type="a{sv}" name="options" direction="in"/>
      <arg type="u" name="response" direction="out"/>
      <arg type="a{sv}" name="results" direction="out"/>
    </method>
    <method name="SaveFile">
      <arg type="o" name="handle" direction="in"/>
      <arg type="s" name="app_id" direction="in"/>
      <arg type="s" name="parent_window" direction="in"/>
      <arg type="s" name="title" direction="in"/>
      <arg type="a{sv}" name="options" direction="in"/>
      <arg type="u" name="response" direction="out"/>
      <arg type="a{sv}" name="results" direction="out"/>
    </method>
    <method name="SaveFiles">
      <arg type="o" name="handle" direction="in"/>
      <arg type="s" name="app_id" direction="in"/>
      <arg type="s" name="parent_window" direction="in"/>
      <arg type="s" name="title" direction="in"/>
      <arg type="a{sv}" name="options" direction="in"/>
      <arg type="u" name="response" direction="out"/>
      <arg type="a{sv}" name="results" direction="out"/>
    </method>
    <property name="version" type="u" access="read"/>
  </interface>
</node>
'''

REQUEST_XML = '''
<node>
  <interface name="org.freedesktop.impl.portal.Request">
    <method name="Close"/>
  </interface>
</node>
'''

FM1_XML = '''
<node>
  <interface name="org.freedesktop.FileManager1">
    <method name="ShowFolders">
      <arg type="as" name="URIs" direction="in"/>
      <arg type="s" name="StartupId" direction="in"/>
    </method>
    <method name="ShowItems">
      <arg type="as" name="URIs" direction="in"/>
      <arg type="s" name="StartupId" direction="in"/>
    </method>
    <method name="ShowItemProperties">
      <arg type="as" name="URIs" direction="in"/>
      <arg type="s" name="StartupId" direction="in"/>
    </method>
  </interface>
</node>
'''


def decode_bytestring(value):
    if value is None:
        return ''
    if isinstance(value, (bytes, bytearray)):
        return bytes(value).rstrip(b'\x00').decode('utf-8', errors='replace')
    if isinstance(value, (list, tuple)):
        return bytes(value).rstrip(b'\x00').decode('utf-8', errors='replace')
    if isinstance(value, str):
        return value.rstrip('\x00')
    return ''


def parse_filters(raw_filters):
    parsed = []
    if not raw_filters:
        return parsed
    for entry in raw_filters:
        if not isinstance(entry, (list, tuple)) or len(entry) < 2:
            continue
        label = str(entry[0])
        globs, mimes = [], []
        for rule in entry[1]:
            if not isinstance(rule, (list, tuple)) or len(rule) < 2:
                continue
            kind, pat = int(rule[0]), str(rule[1])
            if kind == 0:
                globs.append(pat)
            elif kind == 1:
                mimes.append(pat)
        parsed.append({'label': label, 'globs': globs, 'mimes': mimes})
    return parsed


def build_picker_spec(method, title, options):
    opts = options or {}
    folder = decode_bytestring(opts.get('current_folder'))
    current_file = decode_bytestring(opts.get('current_file'))
    current_name = str(opts.get('current_name') or '')
    if current_file and not folder:
        p = Path(current_file)
        folder = str(p.parent)
        if not current_name:
            current_name = p.name
    if not folder or not Path(folder).is_dir():
        folder = str(Path.home())
    if method == 'OpenFile':
        if opts.get('directory'):
            mode = 'directory'
            default_accept = 'Select folder'
        elif opts.get('multiple'):
            mode = 'open-multiple'
            default_accept = 'Open'
        else:
            mode = 'open'
            default_accept = 'Open'
    elif method == 'SaveFile':
        mode = 'save'
        default_accept = 'Save'
    elif method == 'SaveFiles':
        mode = 'save-files'
        default_accept = 'Save here'
    else:
        raise ValueError('Unsupported FileChooser method: ' + method)
    files_list = [decode_bytestring(item) for item in (opts.get('files') or []) if decode_bytestring(item)]
    return {
        'mode': mode,
        'multiple': bool(opts.get('multiple')),
        'title': str(title or default_accept),
        'acceptLabel': str(opts.get('accept_label') or default_accept).replace('_', ''),
        'currentFolder': Path(folder).resolve().as_uri(),
        'currentName': current_name,
        'filters': parse_filters(opts.get('filters')),
        'files': files_list,
    }


def launch_gooba_files(args):
    subprocess.Popen(
        [str(ROOT / 'bin/gooba-files')] + list(args),
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        start_new_session=True,
    )


def handle_fm1(method, uris):
    uris = [u for u in (uris or []) if isinstance(u, str) and u]
    if not uris:
        launch_gooba_files([])
        return
    first = uris[0]
    if method == 'ShowFolders':
        launch_gooba_files([first])
    elif method == 'ShowItems':
        launch_gooba_files(['--select', first])
    elif method == 'ShowItemProperties':
        launch_gooba_files(['--properties', first])


class PortalService:
    def __init__(self, mode='portal'):
        self.mode = mode
        self.loop = GLib.MainLoop()
        self.active = {}
        self.lock = threading.Lock()
        self.portal_info = Gio.DBusNodeInfo.new_for_xml(PORTAL_XML).interfaces[0]
        self.request_info = Gio.DBusNodeInfo.new_for_xml(REQUEST_XML).interfaces[0]
        self.fm1_info = Gio.DBusNodeInfo.new_for_xml(FM1_XML).interfaces[0]

    def run_picker(self, conn, handle, method, title, options, invocation):
        try:
            spec = build_picker_spec(method, title, options)
        except Exception as err:
            invocation.return_dbus_error('org.freedesktop.portal.Error.InvalidArgument', str(err))
            return

        cancelled = threading.Event()
        holder = {'proc': None, 'reg_id': 0}

        def on_request_call(_conn, _sender, _path, _iface, req_method, _params, req_inv):
            if req_method == 'Close':
                cancelled.set()
                proc = holder.get('proc')
                if proc and proc.poll() is None:
                    try:
                        proc.terminate()
                    except OSError:
                        pass
                req_inv.return_value(None)

        try:
            holder['reg_id'] = conn.register_object(handle, self.request_info, on_request_call, None, None)
        except GLib.Error:
            holder['reg_id'] = 0

        with self.lock:
            self.active[handle] = holder

        def worker():
            response_code = 1
            uris = []
            with tempfile.TemporaryDirectory(prefix='gooba-picker-') as tmp:
                result_path = Path(tmp) / 'result.json'
                spec_copy = dict(spec, resultFile=str(result_path))
                env = dict(os.environ, GOOBA_FILES_PICKER=json.dumps(spec_copy))
                proc = subprocess.Popen(
                    ['quickshell', '-p', str(ROOT / 'files.qml')],
                    env=env,
                    stdout=subprocess.DEVNULL,
                    stderr=subprocess.DEVNULL,
                    start_new_session=True,
                )
                holder['proc'] = proc
                if cancelled.is_set() and proc.poll() is None:
                    try:
                        proc.terminate()
                    except OSError:
                        pass
                proc.wait()
                if cancelled.is_set():
                    response_code = 2
                elif result_path.is_file():
                    try:
                        data = json.loads(result_path.read_text())
                        if data.get('ok') and isinstance(data.get('uris'), list) and data['uris']:
                            response_code = 0
                            uris = [str(u) for u in data['uris']]
                    except (OSError, ValueError):
                        pass

            def finish():
                with self.lock:
                    self.active.pop(handle, None)
                if holder['reg_id']:
                    try:
                        conn.unregister_object(holder['reg_id'])
                    except GLib.Error:
                        pass
                results = {'uris': GLib.Variant('as', uris)} if response_code == 0 else {}
                invocation.return_value(GLib.Variant('(ua{sv})', (response_code, results)))
                return False

            GLib.idle_add(finish)

        threading.Thread(target=worker, daemon=True).start()

    def on_portal_call(self, conn, _sender, _path, _iface, method, params, invocation):
        handle, _app_id, _parent, title, options = params.unpack()
        self.run_picker(conn, handle, method, title, options, invocation)

    def on_fm1_call(self, _conn, _sender, _path, _iface, method, params, invocation):
        uris, _startup_id = params.unpack()
        try:
            handle_fm1(method, uris)
            invocation.return_value(None)
        except Exception as err:
            invocation.return_dbus_error('org.freedesktop.DBus.Error.Failed', str(err))

    def on_portal_get_property(self, _conn, _sender, _path, _iface, prop):
        if prop == 'version':
            return GLib.Variant('u', 4)
        return None

    def on_bus_acquired(self, conn, _name):
        if self.mode in ('portal', 'both'):
            conn.register_object('/org/freedesktop/portal/desktop', self.portal_info, self.on_portal_call, self.on_portal_get_property, None)
        if self.mode in ('fm1', 'both'):
            conn.register_object('/org/freedesktop/FileManager1', self.fm1_info, self.on_fm1_call, None, None)

    def run(self):
        name = 'org.freedesktop.FileManager1' if self.mode == 'fm1' else 'org.freedesktop.impl.portal.desktop.gooba'
        Gio.bus_own_name(
            Gio.BusType.SESSION,
            name,
            Gio.BusNameOwnerFlags.ALLOW_REPLACEMENT | Gio.BusNameOwnerFlags.REPLACE,
            self.on_bus_acquired,
            None,
            lambda _conn, _name: self.loop.quit(),
        )
        self.loop.run()


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description='Gooba Files D-Bus portal and FileManager1 service')
    parser.add_argument('--mode', choices=['portal', 'fm1'], default='portal')
    args = parser.parse_args()
    PortalService(args.mode).run()

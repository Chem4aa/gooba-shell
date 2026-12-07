import json, os, shutil, sys, tempfile, unittest
from pathlib import Path
from unittest.mock import Mock, patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'backend'))
from file_manager import Files, Gio, file_extension
from files_portal import build_picker_spec, parse_filters, decode_bytestring, handle_fm1
from tests import test_profile_editor


class ExtensionOpenWithTests(unittest.TestCase):
    def test_remember_checkbox_controls_extension_persistence(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            log_a = root / 'a.log'
            log_b = root / 'b.log'
            txt_a = root / 'a.txt'
            for p in (log_a, log_b, txt_a):
                p.write_text('hello')
            f = Files(root / 'config')
            app_once = Mock(); app_once.launch.return_value = True; app_once.get_display_name.return_value = 'OnceApp'
            app_log = Mock(); app_log.launch.return_value = True; app_log.get_display_name.return_value = 'LogViewer'
            app_txt = Mock(); app_txt.launch.return_value = True; app_txt.get_display_name.return_value = 'TxtEditor'

            # remember=False opens once without persisting
            with patch.object(Gio.DesktopAppInfo, 'new', return_value=app_once):
                f.open_file(str(log_a), 'once.desktop', remember=False)
            self.assertNotIn('.log', f.preferences().get('fileExtensions', {}))
            self.assertNotIn('text/plain', f.preferences().get('fileApps', {}))

            # remember=True saves distinct preferences per extension even for same MIME type
            with patch.object(Gio.DesktopAppInfo, 'new', return_value=app_log):
                f.open_file(str(log_a), 'logviewer.desktop', remember=True)
            with patch.object(Gio.DesktopAppInfo, 'new', return_value=app_txt):
                f.open_file(str(txt_a), 'txteditor.desktop', remember=True)

            self.assertEqual(f.preferences()['fileExtensions']['.log'], 'logviewer.desktop')
            self.assertEqual(f.preferences()['fileExtensions']['.txt'], 'txteditor.desktop')

            # Opening b.log uses .log preference (LogViewer), NOT .txt's text/plain fallback
            with patch.object(Gio.DesktopAppInfo, 'new', side_effect=lambda aid: app_log if aid == 'logviewer.desktop' else app_txt) as lookup:
                Files(f.base).open_file(str(log_b))
                self.assertEqual(lookup.call_args.args, ('logviewer.desktop',))
                Files(f.base).open_file(str(txt_a))
                self.assertEqual(lookup.call_args.args, ('txteditor.desktop',))


class PortalSpecTests(unittest.TestCase):
    def test_build_picker_specs_and_filters(self):
        with tempfile.TemporaryDirectory() as d:
            folder_bytes = (d + '\x00').encode()
            filters = [('Images', [(0, '*.png'), (1, 'image/jpeg')])]
            open_spec = build_picker_spec('OpenFile', 'Import file', {
                'multiple': True,
                'current_folder': folder_bytes,
                'accept_label': '_Import',
                'filters': filters,
            })
            self.assertEqual(open_spec['mode'], 'open-multiple')
            self.assertEqual(open_spec['acceptLabel'], 'Import')
            self.assertEqual(open_spec['currentFolder'], Path(d).resolve().as_uri())
            self.assertEqual(open_spec['filters'][0]['globs'], ['*.png'])
            self.assertEqual(open_spec['filters'][0]['mimes'], ['image/jpeg'])

            dir_spec = build_picker_spec('OpenFile', 'Choose folder', {'directory': True, 'multiple': True, 'current_folder': folder_bytes})
            self.assertEqual(dir_spec['mode'], 'directory')
            self.assertTrue(dir_spec['multiple'])

            save_spec = build_picker_spec('SaveFile', 'Save download', {
                'current_folder': folder_bytes,
                'current_name': 'report.pdf',
            })
            self.assertEqual(save_spec['mode'], 'save')
            self.assertEqual(save_spec['currentName'], 'report.pdf')

            save_many = build_picker_spec('SaveFiles', 'Save files', {
                'current_folder': folder_bytes,
                'files': [b'a.txt\x00', b'b.txt\x00'],
            })
            self.assertEqual(save_many['mode'], 'save-files')
            self.assertEqual(save_many['files'], ['a.txt', 'b.txt'])

    def test_fm1_dispatch_args(self):
            with patch('files_portal.launch_gooba_files') as launch:
                handle_fm1('ShowFolders', ['file:///tmp'])
                launch.assert_called_with(['file:///tmp'])
                handle_fm1('ShowItems', ['file:///tmp/a.txt'])
                launch.assert_called_with(['--select', 'file:///tmp/a.txt'])
                handle_fm1('ShowItemProperties', ['file:///tmp/a.txt'])
                launch.assert_called_with(['--properties', 'file:///tmp/a.txt'])

    def test_expand_folders_on_picker_finish(self):
        from file_manager import Bridge
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            folder = root / 'upload_me'
            sub = folder / 'nested'
            sub.mkdir(parents=True)
            (folder / 'one.txt').write_text('1')
            (sub / 'two.txt').write_text('2')
            (folder / 'link.txt').symlink_to(folder / 'one.txt')
            result_file = root / 'result.json'
            bridge = Bridge()
            seen = []
            bridge.emit = seen.append
            bridge.handle({'op': 'picker-finish', 'id': 'p1', 'ok': True, 'expandFolders': True, 'uris': [folder.as_uri()], 'resultFile': str(result_file)})
            data = json.loads(result_file.read_text())
            self.assertTrue(data['ok'])
            self.assertEqual(data['uris'], [(folder / 'one.txt').as_uri(), (sub / 'two.txt').as_uri()])


class PickerAndOpenWithUiTests(unittest.TestCase):
    def test_picker_open_save_filters_and_open_with_checkbox(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            shutil.copytree(ROOT / 'ui', root / 'ui')
            shutil.copytree(ROOT / 'files', root / 'files')
            code = '''import QtQuick
import Quickshell
import "ui"
import "files"
ShellRoot {
 property var sent:[]
 FloatingWindow {
  visible:true;implicitWidth:1100;implicitHeight:720
  FileManager {
   id:fm;anchors.fill:parent
   pickerConfig:({mode:'save',title:'Save download',acceptLabel:'Save',currentFolder:'file:///home/test',currentName:'file.pdf',resultFile:'/tmp/out.json',filters:[{label:'PDF files',globs:['*.pdf'],mimes:['application/pdf']}]})
   onCommand:msg=>{sent=sent.concat([msg]);}
  }
 }
 Component.onCompleted:fm.receive({init:{home:'file:///home/test',places:[],disks:[],preferences:{},config:{},palette:{}}})
 Timer{interval:120;running:true;onTriggered:{
  let p=fm.activePane;
  p.accept({uri:'file:///home/test',path:'/home/test',parent:'file:///home',entries:[
   {name:'docs',uri:'file:///home/test/docs',directory:true,size:0,modified:1,mime:'inode/directory'},
   {name:'report.pdf',uri:'file:///home/test/report.pdf',directory:false,size:100,modified:1,mime:'application/pdf'},
   {name:'photo.png',uri:'file:///home/test/photo.png',directory:false,size:200,modified:1,mime:'image/png'}
  ],limited:false,free:1234});
  if(p.visibleRows.length!==2)console.error('FILTER_FAILED:'+p.visibleRows.length);
  if(fm.extensionOf('archive.tar.gz')!=='.gz')console.error('EXT_FAILED');
  if(fm.extensionOf('.bashrc')!=='')console.error('DOTFILE_EXT_FAILED');
  fm.confirmPicker();
  let finish=sent.find(m=>m.op==='picker-finish');
  if(!finish||!finish.ok||finish.uris[0]!=='file:///home/test/file.pdf')console.error('SAVE_PICKER_FAILED:'+JSON.stringify(finish));
 }}
 Timer{interval:420;running:true;onTriggered:Qt.quit()}
}'''
            test_profile_editor.UiTests.run_qml(self, root, code)

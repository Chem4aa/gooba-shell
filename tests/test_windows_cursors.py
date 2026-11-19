import io,json,os,struct,sys,tempfile,unittest
from pathlib import Path
from unittest.mock import patch
from PIL import Image
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'backend'))
import windows_cursors as cursors
import appearance

def cur(color='red',hot=(3,4),png=False):
    stream=io.BytesIO();Image.new('RGBA',(32,32),color).save(stream,format='ICO',sizes=[(32,32)],bitmap_format='png' if png else 'bmp')
    blob=bytearray(stream.getvalue());struct.pack_into('<H',blob,2,2);struct.pack_into('<2H',blob,10,*hot);return bytes(blob)
def chunk(tag,value):return tag+struct.pack('<I',len(value))+value+(b'\0' if len(value)%2 else b'')
def ani():
    header=struct.pack('<9I',36,2,3,0,0,0,0,6,3)
    body=b'ACON'+chunk(b'anih',header)+chunk(b'rate',struct.pack('<3I',3,6,9))+chunk(b'seq ',struct.pack('<3I',1,0,1))+chunk(b'LIST',b'fram'+chunk(b'icon',cur('red'))+chunk(b'icon',cur('blue')))
    return b'RIFF'+struct.pack('<I',len(body))+body

class CursorImportTests(unittest.TestCase):
 def test_sequence_hotspots_alpha_and_timing(self):
    with tempfile.TemporaryDirectory() as d:
        p=Path(d)/'Normal_select.ani';p.write_bytes(ani());frames=cursors.decode(p)
        self.assertEqual([f[2] for f in frames],[50,100,150]);self.assertEqual(frames[0][1],(3,4))
        self.assertEqual(frames[0][0].getpixel((10,10)),(0,0,255,255));self.assertEqual(frames[1][0].getpixel((10,10)),(255,0,0,255))
        result=cursors.import_theme(Path(d));data=(Path(d)/'cursors/left_ptr').read_bytes()
        self.assertEqual(struct.unpack_from('<4I',data)[:2],(0x72756358,16))
        self.assertEqual(struct.unpack_from('<I',data,12)[0],21)
        # Third size is 32 px: original hotspot and per-step timing survive serialization.
        offset=struct.unpack_from('<3I',data,16+6*12)[2];record=struct.unpack_from('<9I',data,offset)
        self.assertEqual(record[4:9],(32,32,3,4,50));self.assertEqual(p.read_bytes(),ani())
        self.assertEqual((Path(d)/'cursors/default').resolve(),Path(d)/'cursors/left_ptr')
        before=(Path(d)/'cursors/left_ptr').stat().st_mtime_ns
        self.assertEqual(cursors.import_theme(Path(d)),result);self.assertEqual((Path(d)/'cursors/left_ptr').stat().st_mtime_ns,before)
        preview=appearance.cursor_preview(Path(d)/'cursors/left_ptr',Path(d)/'cache');self.assertTrue(preview)
 def test_static_transparent_cursor_and_malformed_animation(self):
    with tempfile.TemporaryDirectory() as d:
        p=Path(d)/'Normal_select.cur';p.write_bytes(cur((255,0,0,100)));image,hot,delay=cursors.decode(p)[0]
        self.assertEqual(image.getpixel((4,4))[3],100);self.assertEqual(delay,0)
        p.write_bytes(cur((0,255,0,120),png=True));self.assertEqual(cursors.decode(p)[0][0].getpixel((4,4)),(0,255,0,120))
        bad=Path(d)/'Busy.ani';bad.write_bytes(ani()[:-5])
        with self.assertRaises(ValueError):cursors.import_theme(Path(d))
        self.assertFalse((Path(d)/'cursors').exists())
 def test_native_pack_is_not_overwritten(self):
    with tempfile.TemporaryDirectory() as d:
        root=Path(d);(root/'cursors').mkdir();(root/'cursors/default').write_bytes(b'original');(root/'Normal_select.cur').write_bytes(cur())
        self.assertIsNone(cursors.import_theme(root));self.assertEqual((root/'cursors/default').read_bytes(),b'original')
 def test_discovery_imports_user_pack_with_previews(self):
    with tempfile.TemporaryDirectory() as d:
        data=Path(d);root=data/'icons';pack=root/'Example';pack.mkdir(parents=True);(pack/'Normal_select.ani').write_bytes(ani())
        with patch.dict(os.environ,{'XDG_DATA_HOME':d}),patch.object(appearance,'icon_roots',return_value=[root]):
            theme=appearance.themes()['Example'];self.assertTrue(theme['cursors']);self.assertFalse(theme['icons'])
            appearance.validate_selection('appearance.cursorTheme','Example',data/'cache')
            self.assertTrue(appearance.catalog(data/'cache')['cursors'][0]['previews'][0])

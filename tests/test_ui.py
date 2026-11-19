"""Real Qt keyboard interaction checks; optional PySide6 test dependency."""
import os,sys,unittest
os.environ.setdefault('QT_QPA_PLATFORM','offscreen');os.environ.setdefault('QT_QUICK_BACKEND','software')
from pathlib import Path
try:
 from PySide6.QtCore import Qt,QPoint,QUrl
 from PySide6.QtGui import QGuiApplication
 from PySide6.QtQuick import QQuickWindow
 from PySide6.QtQml import QQmlApplicationEngine
 from PySide6.QtTest import QTest
 HAVE_QT=True
except ImportError:HAVE_QT=False

@unittest.skipUnless(HAVE_QT,'Install PySide6 to test Qt UI')
class UIInteractionTests(unittest.TestCase):
 @classmethod
 def setUpClass(cls):
  cls.app=QGuiApplication.instance() or QGuiApplication([]);cls.engine=QQmlApplicationEngine();cls.engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name('Preview.qml').resolve())))
  if not cls.engine.rootObjects():raise RuntimeError('UI failed to load')
  cls.w=cls.engine.rootObjects()[0];QTest.qWait(250)
 def setUp(self):self.w.setEdge('top');self.w.showPanel('home');QTest.qWait(250)
 def test_first_character_and_subsequent_typing(self):
  QTest.keyClick(self.w,Qt.Key_F);QTest.qWait(50);QTest.keyClick(self.w,Qt.Key_I)
  self.assertEqual(self.w.property('activePanel'),'search');self.assertEqual(self.w.property('searchText'),'fi')
 def test_escape_back_then_collapse(self):
  self.w.showPanel('settings');QTest.qWait(50);QTest.keyClick(self.w,Qt.Key_Escape)
  self.assertEqual(self.w.property('activePanel'),'home');QTest.keyClick(self.w,Qt.Key_Escape);self.assertFalse(self.w.property('isOpen'))
 def test_click_outside_collapses(self):
  QTest.mouseClick(self.w,Qt.LeftButton,Qt.NoModifier,QPoint(30,700));self.assertFalse(self.w.property('isOpen'))
 def test_home_edit_button_does_not_search(self):
  QTest.mouseClick(self.w,Qt.LeftButton,Qt.NoModifier,QPoint(965,50));self.assertEqual(self.w.property('activePanel'),'home')
if __name__=='__main__':unittest.main()

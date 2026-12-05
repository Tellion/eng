import contextlib,importlib.util,io,sys,unittest
from pathlib import Path
from unittest.mock import patch
ROOT=Path(__file__).resolve().parents[1]
class DetailsTests(unittest.TestCase):
 def test_summary_has_only_retained_connection_details(self):
  spec=importlib.util.spec_from_file_location('details',ROOT/'account-protocol-details.py');m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
  out=io.StringIO()
  with patch.object(sys,'argv',['details','--ns','ns.example.test','--ip','192.0.2.1','--auth','password']),patch.object(m.Path,'exists',return_value=False),contextlib.redirect_stdout(out):m.main()
  self.assertIn('ns.example.test',out.getvalue());self.assertIn('Not installed',out.getvalue())
  for word in ['Slipstream','BHTTP','HCR','UDP Custom']:self.assertNotIn(word,out.getvalue())

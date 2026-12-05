import contextlib,importlib.util,io,sys,unittest
from pathlib import Path
from unittest.mock import patch
ROOT=Path(__file__).resolve().parents[1]
def load():
 spec=importlib.util.spec_from_file_location('control',ROOT/'service-control.py');m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m);return m
class ServiceControlTests(unittest.TestCase):
 def test_restart_uses_fixed_units(self):
  m=load()
  with patch.object(sys,'argv',['control','restart','ssh']),patch.object(m.subprocess,'run') as run:m.main()
  args=run.call_args.args[0];self.assertEqual(args[:2],['systemctl','restart']);self.assertIn('frimps-v6-tlsmux',args);self.assertNotIn('ssh.service',args)
 def test_unknown_protocol_and_shell_text_never_reach_systemctl(self):
  for name in ['openvpn','ssh;reboot','../../etc/shadow']:
   m=load()
   with patch.object(sys,'argv',['control','restart',name]),patch.object(m.subprocess,'run') as run,contextlib.redirect_stderr(io.StringIO()):
    with self.assertRaises(SystemExit):m.main()
    run.assert_not_called()

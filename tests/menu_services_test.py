import os,shutil,subprocess,tempfile,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
@unittest.skipUnless(shutil.which('bash'),'bash required')
class MenuTests(unittest.TestCase):
 def menu(self,data):
  with tempfile.TemporaryDirectory() as temp:
   root=Path(temp);(root/'menu-v6.sh').write_text((ROOT/'menu-v6.sh').read_text())
   for name in ['ssh-accounts.sh','hysteria1-accounts.sh']:(root/name).write_text('echo CALLED '+name+' "$@"\n')
   return subprocess.run(['bash',str(root/'menu-v6.sh')],input=data,text=True,capture_output=True,timeout=5).stdout
 def test_password_account_list(self):self.assertIn('CALLED ssh-accounts.sh list',self.menu('1\nlist\n0\n'))
 def test_delete_requires_explicit_confirmation(self):
  self.assertNotIn('CALLED',self.menu('2\ndelete\nexample\nNO\n0\n'))
  self.assertIn('CALLED hysteria1-accounts.sh delete example',self.menu('2\ndelete\nexample\nYES\n0\n'))

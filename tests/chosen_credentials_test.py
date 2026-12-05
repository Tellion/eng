import importlib.util, unittest
from pathlib import Path
spec=importlib.util.spec_from_file_location('chosen_manager',Path(__file__).resolve().parents[1]/'xray-manager.py')
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
class ChosenCredentialsTest(unittest.TestCase):
 def test_preserves_chosen_combined_credentials(self):
  values={'uuid':'11111111-2222-4333-8444-555555555555','password':'MyChosenPassword!','sskey':'MDEyMzQ1Njc4OWFiY2RlZg=='}
  c=m.chosen_credentials('combined',values)
  for p in m.PROTOCOLS:
   account=m.new_account(p,'chosen','2027-01-01',credentials=c)
   key='uuid' if p in ('vless','vmess') else 'password'
   self.assertEqual(values['sskey' if p=='shadowsocks' else key],account[key])
 def test_rejects_missing_or_malformed_credentials(self):
  for p,v in [('vless',{}),('vmess',{'uuid':'hello'}),('trojan',{'password':'a\nb'}),('shadowsocks',{'sskey':'short'}),('combined',{})]:
   with self.subTest(protocol=p),self.assertRaises(ValueError):m.chosen_credentials(p,v)
if __name__=='__main__':unittest.main()

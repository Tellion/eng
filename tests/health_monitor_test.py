import os,shutil,subprocess,tempfile,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
@unittest.skipUnless(shutil.which('bash') and shutil.which('timeout'),'Linux shell tools required')
class HealthMonitorTests(unittest.TestCase):
 def test_reports_failure_without_restarting_tunnels(self):
  with tempfile.TemporaryDirectory() as temp:
   root=Path(temp);(root/'service-health-v6.sh').write_text((ROOT/'service-health-v6.sh').read_text());(root/'supported-services.sh').write_text("ENG_SERVICE_UNITS='healthy failed'\n")
   command=root/'systemctl';command.write_text('#!/bin/sh\nprintf "%s\\n" "$*" >>"$ENG_TEST_LOG"\n[ "$1" != is-active ] || [ "$3" != failed ]\n');command.chmod(0o755)
   log=root/'calls';result=subprocess.run(['bash',str(root/'service-health-v6.sh')],env={**os.environ,'PATH':str(root)+':'+os.environ['PATH'],'ENG_TEST_LOG':str(log)},capture_output=True,text=True)
   self.assertEqual(result.returncode,1);self.assertIn('Unhealthy: failed',result.stdout);self.assertNotIn('restart',log.read_text());self.assertNotIn('start ',log.read_text())

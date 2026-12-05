import contextlib
import importlib.util
import io
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
BASH = r'C:/Program Files/Git/bin/bash.exe' if os.name == 'nt' else shutil.which('bash')


class SlowdnsSummaryTest(unittest.TestCase):
    def summary(self, text):
        spec = importlib.util.spec_from_file_location('summary', ROOT / 'slowdns-log-summary.py')
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        output = io.StringIO()
        with contextlib.redirect_stdout(output):
            module.summarize(text)
        return output.getvalue()

    def test_repeated_rejections_do_not_identify_client_or_prove_browsing(self):
        log = 'FORMERR: requester payload size 512 is too small (minimum 1232)\n' * 10
        result = self.summary(log)
        self.assertIn('Repeated', result)
        self.assertIn('10 rejection(s)', result)
        self.assertIn('unrelated probe', result)
        self.assertIn('Keep the server MTU unchanged', result)
        self.assertIn('absence alone is not a server fault', result)

    def test_stream_activity_is_not_reported_as_successful_login(self):
        result = self.summary('begin session abc\nbegin stream abc:3\n')
        self.assertNotIn('[WARN]', result)
        self.assertIn('does not prove SSH login or browsing', result)

    def test_empty_logs_do_not_imply_failure(self):
        result = self.summary('')
        self.assertNotIn('[WARN]', result)
        self.assertIn('absence alone is not a server fault', result)

    def test_failed_sessions_are_not_reported_as_healthy_streams(self):
        result = self.summary('begin session abc\nbegin stream abc:3\nsession abc acceptStreams: chacha20poly1305: message authentication failed\n')
        self.assertIn('encrypted authentication failures: 1', result)
        self.assertIn('no healthy session', result)
        self.assertNotIn('without sampled authentication failures', result)

    def test_mixed_sessions_keep_errors_and_unaffected_streams_separate(self):
        result = self.summary('begin stream good:3\nbegin stream bad:3\nsession bad acceptStreams: chacha20poly1305: message authentication failed\n')
        self.assertIn('authentication failures: 1', result)
        self.assertIn('Stream starts observed in 1 session(s)', result)
        self.assertIn('do not identify a specific phone', result)

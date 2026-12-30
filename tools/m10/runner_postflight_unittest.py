#!/usr/bin/env python3
"""Exercise the real m32 runner with mocked USB/SSH/flash commands; no phone access."""
import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]


class PostflightTests(unittest.TestCase):
    def run_cycle(self, dump_rc, postflight_rc, pre_rc=0, record=True, expected=None):
        with tempfile.TemporaryDirectory(prefix='a50-runner-test-') as temp:
            base = Path(temp)
            (base / 'tools').mkdir()
            (base / 'bin').mkdir()
            runner = base / 'tools/m32_run_test.sh'
            runner.write_bytes((ROOT / 'tools/m32_run_test.sh').read_bytes())

            def script(path, body):
                path.write_text('#!/bin/sh\nset -eu\n' + body + '\n')
                path.chmod(0o700)

            script(base / 'bin/ssh', 'exit 0')
            script(base / 'bin/sleep', 'exit 0')
            script(base / 'bin/lsusb', 'echo "Bus 001 Device 001: ID 04e8:685d Mock Download"')
            script(base / 'bin/heimdall',
                   'echo flash >> "$A50_TEST_AUDIT"\n'
                   'printf "DTB upload successful\\nDTBO upload successful\\nBOOT upload successful\\n"')
            script(base / 'tools/m32_read_618.sh',
                   'echo dump >> "$A50_TEST_AUDIT"\nexit "$A50_TEST_DUMP_RC"')
            script(base / 'tools/m24_preflight.sh',
                   # without an address: the local check of the rollback images, before the flash
                   'if [ $# -eq 0 ]; then echo local >> "$A50_TEST_AUDIT"\n'
                   '  [ "$A50_TEST_PRE_RC" -eq 0 ] || echo "FAIL mock rollback image"\n'
                   '  exit "$A50_TEST_PRE_RC"; fi\n'
                   'echo postflight >> "$A50_TEST_AUDIT"\n'
                   'echo "== live phone (mock)"\n'
                   'if [ "$A50_TEST_POST_RC" -eq 0 ]; then echo "PRE-FLIGHT: ALL CHECKS PASSED"; fi\n'
                   'exit "$A50_TEST_POST_RC"')
            # the real verifier, with a build record of the mock images
            (base / 'tools/verify_test_inputs.py').write_bytes((ROOT / 'tools/verify_test_inputs.py').read_bytes())
            images = {'test.img': b'mock image, never flashed', 'src/m31/dt.img': b'mock dt',
                      'reference/dt-6.18/images/dtbo.img': b'mock dtbo'}
            files = {}
            for name, data in images.items():
                (base / name).parent.mkdir(parents=True, exist_ok=True)
                (base / name).write_bytes(data)
                files[name] = {'size': len(data), 'sha256': hashlib.sha256(data).hexdigest()}
            if not record:
                files['test.img']['sha256'] = '0' * 64
            (base / 'reference/mock').mkdir(parents=True)
            (base / 'reference/mock/mock-build-results.json').write_text(json.dumps({'files': files}))
            audit = base / 'audit.txt'
            env = os.environ.copy()
            env.update(PATH=str(base / 'bin') + os.pathsep + env['PATH'],
                       START_IN_DL='1', A50_TEST_AUDIT=str(audit),
                       A50_TEST_DUMP_RC=str(dump_rc), A50_TEST_POST_RC=str(postflight_rc),
                       A50_TEST_PRE_RC=str(pre_rc))
            result = subprocess.run(['bash', str(runner), 'test.img', 'dump.txt', '192.0.2.1', '1'],
                                    cwd=base, env=env, text=True, capture_output=True, timeout=10)
            events = audit.read_text().splitlines()
            self.assertEqual(events, expected or ['local', 'flash', 'flash', 'dump', 'postflight'],
                             result.stdout + result.stderr)
            return result

    def test_unknown_image_is_never_flashed(self):
        result = self.run_cycle(0, 0, record=False, expected=['local'])
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('nothing flashed', result.stdout)

    def test_bad_rollback_image_stops_before_the_flash(self):
        result = self.run_cycle(0, 0, pre_rc=1, expected=['local', 'local'])
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('nothing flashed', result.stdout)

    def test_missing_dump_still_checks_restore(self):
        result = self.run_cycle(1, 0)
        self.assertEqual(result.returncode, 1)
        self.assertIn('post-flight passed', result.stdout)

    def test_complete_dump_checks_restore(self):
        result = self.run_cycle(0, 0)
        self.assertEqual(result.returncode, 0)
        self.assertIn('PRE-FLIGHT: ALL CHECKS PASSED', result.stdout)

    def test_bad_restore_fails_with_complete_dump(self):
        self.assertNotEqual(self.run_cycle(0, 1).returncode, 0)

    def test_bad_restore_and_missing_dump_both_observed(self):
        self.assertNotEqual(self.run_cycle(1, 1).returncode, 0)


if __name__ == '__main__':
    unittest.main()

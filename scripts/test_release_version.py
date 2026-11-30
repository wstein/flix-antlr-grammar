"""Check release version alignment and the actual Pages tag guard."""
import json
import os
from pathlib import Path
import subprocess
import unittest

ROOT = Path(__file__).resolve().parent.parent


class ReleaseVersionTest(unittest.TestCase):
    def test_release_versions_align(self):
        root = json.loads((ROOT / 'package.json').read_text())
        target = json.loads((ROOT / 'antlr-ng/package.json').read_text())
        lock = json.loads((ROOT / 'antlr-ng/package-lock.json').read_text())
        properties = dict(line.split('=', 1) for line in (ROOT / 'gradle.properties').read_text().splitlines() if '=' in line)
        self.assertRegex(root['version'], r'^\d+\.\d+\.\d+$')
        self.assertEqual(target['version'], root['version'])
        self.assertEqual(lock['version'], root['version'])
        self.assertEqual(lock['packages']['']['version'], root['version'])
        self.assertEqual(properties['version'], root['version'])

    def test_release_tag_guards(self):
        for workflow_name in ('pages.yml', 'release.yml'):
            self.check_tag_guard(workflow_name)

    def check_tag_guard(self, workflow_name):
        workflow = (ROOT / '.github/workflows' / workflow_name).read_text()
        self.assertIn('ref: ${{ inputs.tag || github.ref_name }}', workflow)
        start = workflow.index('      - name: Tag must match package.json\n        run: |\n')
        body = workflow[start:].split('        run: |\n', 1)[1].split('\n      - name:', 1)[0]
        guard = '\n'.join(line[10:] for line in body.splitlines())
        guard = guard.replace('${{ inputs.tag || github.ref_name }}', '$TEST_TAG')
        version = json.loads((ROOT / 'package.json').read_text())['version']
        for tag, expected in [(f'v{version}', 0), (f'v{version}-other', 1), (version, 1)]:
            result = subprocess.run(['bash', '-e', '-c', guard], cwd=ROOT,
                                    env={'PATH': os.environ['PATH'], 'TEST_TAG': tag},
                                    capture_output=True, text=True)
            self.assertEqual(result.returncode, expected, (tag, result.stderr))


if __name__ == '__main__':
    unittest.main()

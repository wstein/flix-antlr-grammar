"""Check release version alignment and the actual Pages tag guard."""
import json
import os
from pathlib import Path
import subprocess
import tempfile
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
        self.assertIn('ref: refs/tags/${{ inputs.tag || github.ref_name }}', workflow)
        self.assertIn('RELEASE_TAG: ${{ inputs.tag || github.ref_name }}', workflow)
        start = workflow.index('      - name: Tag must match package.json\n')
        body = workflow[start:].split('        run: |\n', 1)[1].split('\n      - name:', 1)[0]
        guard = '\n'.join(line[10:] for line in body.splitlines())
        self.assertNotIn('${{', guard)
        version = json.loads((ROOT / 'package.json').read_text())['version']
        for tag, expected in [(f'v{version}', 0), (f'v{version}-other', 1), (version, 1), ('', 1), (None, 1)]:
            env = {'PATH': os.environ['PATH']}
            if tag is not None:
                env['RELEASE_TAG'] = tag
            result = subprocess.run(['bash', '-e', '-c', guard], cwd=ROOT,
                                    env=env,
                                    capture_output=True, text=True)
            self.assertEqual(result.returncode, expected, (workflow_name, tag, result.stderr))

    def test_qualified_tag_does_not_resolve_a_branch(self):
        with tempfile.TemporaryDirectory() as temporary:
            repo = Path(temporary) / 'repo'
            subprocess.run(['git', 'clone', '--quiet', '--shared', '--no-tags', '--no-checkout', str(ROOT), str(repo)], check=True)
            def git(*args):
                return subprocess.run(['git', '-C', str(repo), *args], capture_output=True, text=True, check=True).stdout.strip()
            tag_commit = git('rev-parse', 'HEAD')
            original = subprocess.run(['git', '-C', str(repo), 'cat-file', 'commit', tag_commit],
                                      capture_output=True, check=True).stdout
            # Create a distinct valid commit object without changing Git identity or needing history.
            branch_commit = subprocess.run(['git', '-C', str(repo), 'hash-object', '-t', 'commit', '-w', '--stdin'],
                                           input=original + b'\nfixture branch\n', capture_output=True,
                                           check=True).stdout.decode().strip()
            git('update-ref', 'refs/heads/v0.1.0', branch_commit)
            missing = subprocess.run(['git', '-C', str(repo), 'show-ref', '--verify', '--quiet',
                                      'refs/tags/v0.1.0'], check=False)
            self.assertNotEqual(missing.returncode, 0)
            git('update-ref', 'refs/tags/v0.1.0', tag_commit)
            self.assertEqual(git('rev-parse', 'refs/tags/v0.1.0'), tag_commit)
            self.assertEqual(git('rev-parse', 'refs/heads/v0.1.0'), branch_commit)
            self.assertNotEqual(tag_commit, branch_commit)


if __name__ == '__main__':
    unittest.main()

#!/usr/bin/env python3
"""Run the separately pinned stable 0.81 identity gate after the 0.80 gate."""
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import sys
import urllib.request
import zipfile

ROOT = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location('binding', ROOT / 'scripts/flix-spec-conformance.py')
binding = importlib.util.module_from_spec(spec)
spec.loader.exec_module(binding)


def artifact(name, expected, variable):
    configured = os.environ.get(variable)
    path = Path(configured).resolve() if configured else ROOT / 'build/flix-spec-artifacts' / f'{name}-0.81.0.jar'
    if not path.exists():
        if configured:
            raise ValueError(f'artifact does not exist: {path}')
        url = f'https://wstein.github.io/flix-spec/maven/io/github/wstein/{name}/0.81.0/{name}-0.81.0.jar'
        with urllib.request.urlopen(url) as response:
            data = response.read()
        if hashlib.sha256(data).hexdigest() != expected:
            raise ValueError(f'SHA-256 mismatch downloading {url}')
        path.parent.mkdir(parents=True, exist_ok=True)
        temporary = path.with_suffix('.download')
        temporary.write_bytes(data)
        temporary.replace(path)
    binding.require_digest(path, expected)
    return path


def main():
    if len(sys.argv) != 1:
        raise ValueError('this gate takes no positional arguments')
    baseline = json.loads((ROOT / 'conformance/baseline-081.json').read_text())
    runner = artifact('flix-spec-runner', baseline['runnerSha256'], 'FLIX_SPEC_081_RUNNER')
    data = artifact('flix-spec', baseline['dataSha256'], 'FLIX_SPEC_081_DATA')
    source = ROOT / 'build/flix-spec-data' / baseline['dataSha256']
    source.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(data) as bundle:
        for entry in bundle.infolist():
            if not (source / entry.filename).resolve().is_relative_to(source.resolve()):
                raise ValueError('unsafe data bundle path')
        bundle.extractall(source)
    binding.require_bundle(source, data)
    pin = json.loads((source / 'pin.json').read_text())
    if (pin['upstream']['tag'] != 'v0.81.0' or pin['upstream']['commit'] != baseline['pinCommit'] or
            pin['treeKindDigest'] != baseline['treeKindDigest'] or
            pin['tokenKindDigest'] != baseline['tokenKindDigest']):
        raise ValueError('0.81 compiler or vocabulary pin differs from the recorded contract')
    actual = ROOT / 'build/flix-spec-projection'
    actual.mkdir(parents=True, exist_ok=True)
    for previous in actual.glob('*.json'):
        previous.unlink()
    subprocess.run([str(ROOT / 'gradlew'), '-p', str(ROOT), '-q', ':antlr4:projectFixtures'],
                   env=dict(os.environ, FLIX_SPEC=str(source)), check=True)
    report_path = ROOT / 'build/flix-spec-report-081.json'
    report_path.unlink(missing_ok=True)
    command = ['java', '-jar', str(runner), '--spec-root', str(source), '--source-root', str(source),
               '--actual', str(actual), '--map', str(ROOT / 'conformance/projection-map.json'),
               '--accepted', str(ROOT / 'conformance/accepted-081.json'), '--report', str(report_path),
               '--baseline', str(baseline['baseline']), '--depth-floor', str(baseline['depthFloor'])]
    result = subprocess.run(command, check=False)
    if result.returncode not in (0, 1) or not report_path.exists():
        raise ValueError(f'runner input/execution failure: exit {result.returncode}')
    report = json.loads(report_path.read_text())
    contract = {'measuredAt': {'reportSchemaVersion': 9, 'fixtureRevision': baseline['fixtureRevision'],
                               'fixtures': baseline['fixtures'], 'canonicalNodesExpected': baseline['canonicalNodesExpected']},
                'depthFloor': baseline['depthFloor'], 'legacyWalkDepthFloor': baseline['legacyWalkDepthFloor']}
    binding.require_report(report, contract)
    canonical, walk = binding.require_depth(report, contract)
    print(f'0.81 depth: canonical {canonical}%, legacy walk {walk}%')
    return result.returncode


if __name__ == '__main__':
    try:
        sys.exit(main())
    except (ValueError, OSError, subprocess.CalledProcessError, zipfile.BadZipFile) as error:
        print(f'error: {error}', file=sys.stderr)
        sys.exit(2)

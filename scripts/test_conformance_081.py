"""Identity and provenance checks for the independent 0.81 gate."""
import json
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parent.parent


def identities(entries):
    return {f"{x['fixture']}|{x['path']}|{x['reason']}" for x in entries}


class Gate081Test(unittest.TestCase):
    def test_accepted_identities_are_only_historical_or_individually_approved(self):
        old = json.loads((ROOT / 'conformance/remaining-divergences.json').read_text())
        approved = json.loads((ROOT / 'conformance/approved-081-recovery.json').read_text())
        accepted = json.loads((ROOT / 'conformance/accepted-081.json').read_text())
        self.assertEqual(accepted['fixtureRevision'], approved['fixtureRevision'])
        self.assertEqual(set(accepted['lanes']['oracle_conformance']), identities(old) | identities(approved['divergences']))
        self.assertNotIn('expressions__missing-binary-operator.json',
                         {value.split('|', 1)[0] for value in accepted['lanes']['oracle_conformance']})

    def test_stable_artifact_pins(self):
        pin = json.loads((ROOT / 'conformance/baseline-081.json').read_text())
        self.assertEqual(pin['dataSha256'], '5e95e6400e9c87193b46f32f9a45e468101390874d29f16f2b92e16a5051d098')
        self.assertEqual(pin['runnerSha256'], '548bd3520f0eeb3eb14f3798896e9032b4fca045c33fbaad1bdb050e182a32f7')
        self.assertEqual(pin['fixtureRevision'], 'f2bbe194d7c2a09e2f6d16cba3a66040ef6d2b081deb5a8b3bdac2d72396411f')
        old = json.loads((ROOT / 'conformance/baseline.json').read_text())
        accepted = json.loads((ROOT / 'conformance/accepted-081.json').read_text())
        self.assertLessEqual(pin['baseline'], len(accepted['lanes']['oracle_conformance']))
        self.assertGreaterEqual(pin['depthFloor'], old['depthFloor'])
        self.assertGreaterEqual(pin['legacyWalkDepthFloor'], old['legacyWalkDepthFloor'])
        self.assertEqual(pin['fixtures'], 172)
        self.assertEqual(pin['canonicalNodesExpected'], 2466)


if __name__ == '__main__':
    unittest.main()

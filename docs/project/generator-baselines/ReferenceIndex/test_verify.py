"""Offline and failure controls for the reference index."""

from copy import deepcopy
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

import verify


INDEX = json.loads((verify.HERE / "index-v1.json").read_bytes())
SCRATCH = verify.ROOT / ".build" / "C01ReferenceIndex"


class IndexTests(unittest.TestCase):
    def setUp(self):
        SCRATCH.mkdir(parents=True, exist_ok=True)
        temporary = tempfile.TemporaryDirectory(dir=SCRATCH)
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.index = deepcopy(INDEX)
        paths = verify.DEPENDENCIES.union(*verify.PUBLIC_REFERENCES.values())
        for sample in verify.SAMPLES:
            paths.update(verify.BASELINES / sample / name for name in ("sources-v1.json", "verify.py", "README.md"))
        paths.update(verify.BASELINES / "ReferenceIndex" / name for name in ("verify.py", "index-v1.json"))
        for path in paths:
            target = self.root / path
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(verify.ROOT / path, target)

    def invoke(self, *args):
        mode = ["-O"] if sys.flags.optimize else []
        script = self.root / verify.BASELINES / "ReferenceIndex/verify.py"
        return subprocess.run(
            [sys.executable, "-B", *mode, script, *args],
            cwd=self.root, capture_output=True, text=True, check=False,
        )

    def require_failure(self, result, message):
        self.assertEqual(result.returncode, 1, result)
        self.assertEqual(result.stdout, "")
        self.assertIn(message, result.stderr)

    def repin_manifest(self, name, data):
        path = self.root / verify.BASELINES / name / "sources-v1.json"
        path.write_bytes(data)
        self.index["samples"][name]["manifest_sha256"] = hashlib.sha256(data).hexdigest()

    def test_bad_index_version_missing_identity_and_duplicate_member(self):
        for version in (2, True, "1"):
            with self.subTest(version=version):
                self.index["version"] = version
                with self.assertRaisesRegex(ValueError, "index: expected version 1"):
                    verify.verify(self.root, self.index, metadata_only=True)
        self.index["version"] = 1
        self.index["samples"].pop("PhonologySources")
        with self.assertRaisesRegex(ValueError, "sample index: unexpected fields or identities"):
            verify.verify(self.root, self.index, metadata_only=True)

        index = self.root / verify.BASELINES / "ReferenceIndex/index-v1.json"
        index.write_text('{"version":1,"version":2}', encoding="utf-8")
        self.require_failure(self.invoke("--metadata-only"), "duplicate JSON member 'version'")

    def test_metadata_only_succeeds_without_local_cache_or_replay(self):
        self.assertFalse((self.root / ".build").exists())
        result = self.invoke("--metadata-only")
        self.assertEqual(result.returncode, 0, result)
        self.assertEqual(result.stderr, "")
        report = json.loads(result.stdout)
        self.assertEqual(report["mode"], "metadata-only")
        self.assertIs(report["empirical_replay"], False)
        self.assertEqual([row["sample"] for row in report["samples"]], list(verify.SAMPLES))
        self.assertTrue(all("report_sha256" not in row for row in report["samples"]))
        self.assertFalse((self.root / ".build").exists())

    def test_missing_and_misidentified_raw_input_fail_without_a_summary(self):
        missing = self.invoke()
        self.require_failure(missing, "C01: verifier failed")
        self.assertIn("concepticon.tsv", missing.stderr)
        input_path = self.root / ".build/m3-sources/concepticon.tsv"
        input_path.parent.mkdir(parents=True)
        input_path.write_bytes(b"ID\tGLOSS\n1\tCONTROL\n")
        corrupt = self.invoke()
        self.require_failure(corrupt, "C01: verifier failed")
        self.assertIn("concepticon.tsv: SHA-256 mismatch", corrupt.stderr)

    def test_repinning_cannot_hide_wrong_manifest_version_or_identity(self):
        child = json.loads((self.root / verify.BASELINES / "C01/sources-v1.json").read_bytes())
        child["version"] = 2
        self.repin_manifest("C01", json.dumps(child).encode("utf-8"))
        with self.assertRaisesRegex(ValueError, "C01 source manifest: expected version 1"):
            verify.verify(self.root, self.index, metadata_only=True)

        child["version"] = 1
        child["comparison_id_namespace"] = "Unrelated reference release"
        self.repin_manifest("C01", json.dumps(child).encode("utf-8"))
        with self.assertRaisesRegex(ValueError, "C01: unexpected source manifest identity"):
            verify.verify(self.root, self.index, metadata_only=True)

        raw = (self.root / verify.BASELINES / "SoundSources/sources-v1.json").read_bytes()
        self.repin_manifest("C01", raw)
        with self.assertRaisesRegex(ValueError, "C01: unexpected source manifest identity"):
            verify.verify(self.root, self.index, metadata_only=True)

    def test_repinning_c01_source_contradictions_fails_before_replay(self):
        baseline = self.root / verify.BASELINES / "C01/sources-v1.json"
        original = json.loads(baseline.read_bytes())
        index_path = self.root / verify.BASELINES / "ReferenceIndex/index-v1.json"
        cases = [
            (("sources", "ids", "release"), "IDS CLDF v3.0", "unexpected source identity for ids"),
            (("sources", "ids", "table_url"), original["sources"]["key"]["table_url"], "unexpected source identity for ids"),
            (("sources", "ids"), None, "C01 sources: unexpected fields or identities"),
            (("sources", "lingva", "sha256"), "0" * 64, "Lingva table pin disagrees with tracked dependencies"),
            (("sources", "lingva", "path"), "data/common-concepts/sources.json", "unexpected source identity for lingva"),
            (("attribution_index", "sha256"), "0" * 64, "attribution index pin disagrees with tracked dependencies"),
            (("attribution_index",), {
                "path": "data/common-concepts/concepts.tsv", "sha256": original["sources"]["lingva"]["sha256"],
            }, "attribution index pin disagrees with tracked dependencies"),
        ]
        for fields, replacement, message in cases:
            child = deepcopy(original)
            member = child
            for field in fields[:-1]:
                member = member[field]
            if replacement is None:
                del member[fields[-1]]
            else:
                member[fields[-1]] = replacement
            self.repin_manifest("C01", json.dumps(child).encode("utf-8"))
            index_path.write_text(json.dumps(self.index), encoding="utf-8")
            for mode in ((), ("--metadata-only",)):
                with self.subTest(fields=fields, mode=mode):
                    self.require_failure(self.invoke(*mode), message)

    def test_repinning_cannot_hide_cross_baseline_dependency_drift(self):
        manifest = self.root / verify.BASELINES / "PhonologySources/sources-v1.json"
        child = json.loads(manifest.read_bytes())
        child["sound_sources"]["sources-v1.json"] = "0" * 64
        self.repin_manifest("PhonologySources", json.dumps(child).encode("utf-8"))
        with self.assertRaisesRegex(ValueError, "PhonologySources: unexpected SoundSources dependency pins"):
            verify.verify(self.root, self.index, metadata_only=True)

    def test_replay_checks_all_four_children_before_claiming_success(self):
        controls = [b'{"control":1}\n', b'{"control":2}\n', b'{"control":3}\n', b'{"control":4}\n']
        for name, stdout in zip(verify.SAMPLES, controls, strict=True):
            self.index["samples"][name]["report_sha256"] = hashlib.sha256(stdout).hexdigest()
        passed = [subprocess.CompletedProcess([], 0, stdout, b"") for stdout in controls]
        with patch.object(verify.subprocess, "run", side_effect=passed) as run:
            report = verify.verify(self.root, self.index, metadata_only=False)
        self.assertIs(report["empirical_replay"], True)
        self.assertEqual(report["mode"], "empirical")
        self.assertEqual([call.args[0][-1] for call in run.call_args_list],
                         [str(self.root / verify.BASELINES / name / "verify.py") for name in verify.SAMPLES])
        self.assertEqual([item["report_sha256"] for item in report["samples"]],
                         [hashlib.sha256(stdout).hexdigest() for stdout in controls])
        self.assertTrue(all(("-O" in call.args[0]) == bool(sys.flags.optimize) for call in run.call_args_list))
        self.assertTrue(all(call.kwargs["capture_output"] for call in run.call_args_list))

        failed = subprocess.CompletedProcess([], 1, controls[-1], b"missing cache")
        with patch.object(verify.subprocess, "run", side_effect=[*passed[:-1], failed]):
            with self.assertRaisesRegex(ValueError, "GrammarSources: verifier failed"):
                verify.verify(self.root, self.index, metadata_only=False)
        changed = subprocess.CompletedProcess([], 0, b'{"changed":true}\n', b"")
        with patch.object(verify.subprocess, "run", side_effect=[*passed[:-1], changed]):
            with self.assertRaisesRegex(ValueError, "GrammarSources: report SHA-256 mismatch"):
                verify.verify(self.root, self.index, metadata_only=False)

    def test_reserved_scope_rejects_an_indexed_path(self):
        self.index["context"]["reserved_holdouts"]["path"] = "unused-private-placeholder"
        with self.assertRaisesRegex(ValueError, "reserved holdouts must stay outside the index"):
            verify.verify(self.root, self.index, metadata_only=True)

    def test_tracked_runtime_dependency_and_verifier_must_match_pins(self):
        dependency = self.root / "docs/project/diphthong-inventory-research.py"
        original = dependency.read_bytes()
        dependency.write_bytes(original + b"\n# changed\n")
        with self.assertRaisesRegex(ValueError, "diphthong-inventory-research.py: SHA-256 mismatch"):
            verify.verify(self.root, self.index, metadata_only=True)
        dependency.write_bytes(original)
        child = self.root / verify.BASELINES / "C01/verify.py"
        child.write_bytes(child.read_bytes() + b"\n# changed\n")
        with self.assertRaisesRegex(ValueError, "C01/verify.py: SHA-256 mismatch"):
            verify.verify(self.root, self.index, metadata_only=True)


if __name__ == "__main__":
    unittest.main()

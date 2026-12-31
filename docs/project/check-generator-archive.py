"""Planning probe for the macOS SDK and independent ZIP readers. No generator code."""
import json
import os
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory
from zipfile import ZIP_DEFLATED, ZIP_STORED, ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parents[2]
SCRATCH = ROOT / ".build" / "generator-archive-plan"
PROBE = """
import CryptoKit
import Darwin
import Foundation
import zlib

let fixture = Array("123456789".utf8)
precondition(crc32(0, fixture, UInt32(fixture.count)) == 0xcbf43926)
let fields: [UInt64] = [42, 1, 0, 0, 0, 0]
let message = fields.reduce(into: Data("Lingva|rng1|taxonomy.families|".utf8)) { data, field in
    withUnsafeBytes(of: field.bigEndian) { data.append(contentsOf: $0) }
}
precondition(Array(SHA256.hash(data: message).prefix(8)) == [198, 211, 17, 233, 186, 146, 74, 247])
let lock = open("lock", O_RDWR | O_CREAT | O_NOFOLLOW, 0o600)
precondition(lock >= 0 && flock(lock, LOCK_EX | LOCK_NB) == 0)
try Data([1]).write(to: URL(fileURLWithPath: "one"))
try Data([2]).write(to: URL(fileURLWithPath: "two"))
precondition(renameatx_np(AT_FDCWD, "one", AT_FDCWD, "project", UInt32(RENAME_EXCL)) == 0)
precondition(renameatx_np(AT_FDCWD, "two", AT_FDCWD, "project", UInt32(RENAME_EXCL)) == -1)
precondition(errno == EEXIST)
let original = try Data(contentsOf: URL(fileURLWithPath: "project"))
precondition(original == Data([1]))
precondition(rename("two", "project") == 0)
let replacement = try Data(contentsOf: URL(fileURLWithPath: "project"))
precondition(replacement == Data([2]))
precondition(close(lock) == 0)
print("SDK CRC, SHA-256, advisory lock, exclusive create and replacement passed")
"""


def check_sdk(work):
    env = os.environ.copy()
    env.update(HOME=str(work), TMPDIR=str(work), CLANG_MODULE_CACHE_PATH=str(work / "cache"))
    (work / "main.swift").write_text(PROBE)
    target = os.uname().machine + "-apple-macosx14.0"
    subprocess.run(["swiftc", "-target", target, "-swift-version", "6", "-module-cache-path",
                    "cache", "main.swift", "-o", "probe"], cwd=work, env=env, check=True)
    subprocess.run(["./probe"], cwd=work, env=env, check=True)


def check_language_files(members):
    """Check a synthetic package link. Neither sample contains an English–Basque link."""
    manifest = json.loads(members["generation.json"])
    packages = manifest["languages"]
    assert set(packages) == {"en", "eu"}
    assert {item["path"] for item in packages.values()} == set(members) - {"generation.json"}
    for language_id, item in packages.items():
        assert item["path"] == f"languages/{language_id}.json"
        document = json.loads(members[item["path"]])
        rows = document["data"] if document["kind"] == "languages" else [document["data"]]
        assert [row["id"] for row in rows] == item["varieties"]
        if language_id == "en":
            assert document["schemaVersion"] == 33 and document["familyHierarchy"]
            assert [len(row["description"]["clauseReadings"]) for row in rows] == [3, 1]
            assert all(row["alias"] == "English" and row["relations"] == [
                {"kind": "dialectOf", "targetLanguageID": "en"}] for row in rows)
        else:
            assert document["schemaVersion"] == 30 and len(rows) == 1
            assert not rows[0]["relations"]
    link = manifest["probeLink"]
    assert link["from"] != link["to"] and set(link.values()) == set(packages)


def check_readers(work):
    samples = ROOT / "docs/lingvakit/samples"
    basque = (samples / "basque-readings.json").read_bytes()
    english = (samples / "english-varieties.json").read_bytes()
    original_path = "languages/" + json.loads(basque)["data"]["id"] + ".json"
    languages = {
        "en": {"path": "languages/en.json", "varieties": ["en-us-i01", "en-gb-i01"]},
        "eu": {"path": "languages/eu.json", "varieties": ["eu-source-9-10"]},
    }
    grouped = {languages["en"]["path"]: english, languages["eu"]["path"]: basque}
    for label, files in [("draft", {}), ("sample", {original_path: basque}), ("grouped", grouped)]:
        metadata = {"probe": True, "files": list(files)}
        if label == "grouped":
            metadata.update(languages=languages, probeLink={"from": "en", "to": "eu"})
        marker = json.dumps(metadata).encode()
        members = {"generation.json": marker, **files}
        for method in (ZIP_STORED, ZIP_DEFLATED):
            archive = work / f"{label}-{method}.lingva"
            with ZipFile(archive, "w", allowZip64=False) as output:
                for name, data in members.items():
                    output.writestr(ZipInfo(name), data, compress_type=method)
            with ZipFile(archive) as source:
                assert source.namelist() == list(members)
                assert source.testzip() is None
                extracted = {}
                for name, data in members.items():
                    assert source.read(name) == data
                    result = subprocess.run(["/usr/bin/unzip", "-p", archive, name],
                                            check=True, stdout=subprocess.PIPE)
                    assert result.stdout == data
                    extracted[name] = result.stdout
                if label == "grouped":
                    check_language_files(extracted)
            print(f"{label} method {method}: {archive.stat().st_size} bytes, both readers matched")
    print("English v33 US/UK dialectOf en, Basque v30 and synthetic package link passed")


if __name__ == "__main__":
    SCRATCH.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=SCRATCH) as scratch:
        check_sdk(Path(scratch))
        check_readers(Path(scratch))

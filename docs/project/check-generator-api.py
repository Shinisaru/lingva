"""Type-check the planning excerpt as a Swift 6 client. No package edits."""
import os
import re
import subprocess
from pathlib import Path
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[2]
SCRATCH = ROOT / ".build" / "generator-api-plan"


def check(directory):
    env = os.environ.copy()
    for key, name in (("TMPDIR", "tmp"), ("HOME", "home"), ("CLANG_MODULE_CACHE_PATH", "cache"),
                      ("SWIFT_MODULECACHE_PATH", "cache")):
        path = directory / name
        path.mkdir(exist_ok=True)
        env[key] = str(path)

    def swift(*args, reject=None):
        command = ["swiftc", "-swift-version", "6", "-parse-as-library", "-I", str(directory), *args]
        result = subprocess.run(command, cwd=directory, env=env, text=True, capture_output=True)
        if reject is None and result.returncode == 0:
            return
        if reject and result.returncode == 1 and reject in result.stderr:
            return
        raise RuntimeError(f"Unexpected result from {command}\n{result.stderr}")

    def emit(module, *files):
        swift("-whole-module-optimization", "-emit-module", "-module-name", module, "-emit-module-path", module + ".swiftmodule", *files)

    text = Path(__file__).with_name("generator-api-proposal.md").read_text()
    interface, client = re.findall(r"```swift\n(.*?)```", text, re.S)
    plan = Path(__file__).with_name("generator-api-plan.md").read_text()
    example, = re.findall(r"```swift\n(.*?)```", plan, re.S)
    client += "\nfunc runStepOne(at url: URL) async throws {\n" + example + "\n_ = pending\n}\n"
    # Supply bodies solely for the type checker. Never link or run this module.
    interface = interface.replace("{ get }", "{ fatalError() }")
    interface = re.sub(r"^    public (?:static )?(?:func |init\().+$",
                       lambda line: line.group() + " { fatalError() }", interface, flags=re.M)
    (directory / "Contract.swift").write_text(interface)
    (directory / "Client.swift").write_text(client)
    sources = sorted(str(path) for path in (ROOT / "LingvaKit").rglob("*.swift"))
    emit("LingvaKit", *sources)
    emit("LingvaGenerator", "Contract.swift")
    swift("-typecheck", "Client.swift")
    print(f"Swift 6 interface, external client and Step 1 example passed with {len(sources)} core sources")
    for action, supplied, expected in (("apply", "StageID", "ReviewToken"),
                                       ("families", "LineageID", "SourceID"),
                                       ("finalize", "ReviewToken", "FinalizationToken")):
        bad_call = ("GenerationRequest.families(for: t)" if action == "families"
                    else f"try await p.{action}(t)")
        (directory / "Invalid.swift").write_text(
            "import LingvaGenerator\n"
            f"func invalid(_ p: GenerationProject, _ t: {supplied}) async throws {{\n"
            f"    _ = {bad_call}\n}}\n")
        swift("-typecheck", "Invalid.swift",
              reject=f"cannot convert value of type '{supplied}' to expected argument type '{expected}'")
        print(f"Rejected {supplied} as {expected}")


if __name__ == "__main__":
    SCRATCH.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=SCRATCH) as scratch:
        check(Path(scratch))

#!/usr/bin/env python3
"""Build Handy, enable its keyboard in Settings, and insert a fixture in a separate app.

Requires Xcode, an installed iPhone Simulator runtime, and XcodeGen. Pass a new
evidence directory; the helper boots and deletes its own simulator. Its result
bundle includes the editor screenshot. Run from anywhere in this checkout.
"""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile


def run(*args):
    subprocess.run(args, check=True)


def output(*args):
    return subprocess.check_output(args, text=True).strip()


def verify(repo, evidence, work, simulator):
    scheme = "HandyPhone"
    platform = ["-destination", "id=" + simulator, "-parallel-testing-enabled", "NO"]
    bundle = "com.sbeeredd04.handy.phone"
    build = work / "build"
    handy = ["xcodebuild", "-project", repo / "companion/ios/HandyPhone.xcodeproj",
             "-scheme", scheme, "-derivedDataPath", build, *platform]
    run(*handy, "build-for-testing")
    run("xcrun", "simctl", "install", simulator, build / "Build/Products/Debug-iphonesimulator/HandyPhone.app")
    data = Path(output("xcrun", "simctl", "get_app_container", simulator, bundle, "data"))
    marker = data / "Library/Caches/HandyKeyboardVerification"
    marker.parent.mkdir(parents=True, exist_ok=True)
    marker.touch()
    run(*handy, "-only-testing:HandyPhoneTests/HandoffTests/testStageExternalEditorFixture",
        "-resultBundlePath", evidence / "stage.xcresult", "test-without-building")
    if marker.exists():
        raise RuntimeError("The staging test did not consume its simulator fixture marker.")

    editor = work / "editor"
    shutil.copytree(Path(__file__).resolve().parent / "ios-editor", editor)
    run("xcodegen", "generate", "--spec", editor / "project.yml", "--project", editor)
    run("xcodebuild", "-project", editor / "ExternalEditor.xcodeproj", "-scheme", "ExternalEditor",
        "-derivedDataPath", work / "editor-build", *platform,
        "-resultBundlePath", evidence / "editor.xcresult", "test")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("evidence", type=Path, help="new directory for .xcresult files")
    args = parser.parse_args()
    evidence = args.evidence.resolve()
    evidence.mkdir(parents=True, exist_ok=False)
    repo = Path(output("git", "-C", Path(__file__).resolve().parent, "rev-parse", "--show-toplevel"))
    runtimes = json.loads(output("xcrun", "simctl", "list", "runtimes", "--json"))["runtimes"]
    ios = [r for r in runtimes if r["isAvailable"] and r["name"].startswith("iOS ")
           and int(r["version"].split(".")[0]) >= 17]
    if not ios:
        raise SystemExit("Install an iOS 17 or later Simulator runtime in Xcode.")
    runtime = max(ios, key=lambda r: tuple(map(int, r["version"].split("."))))
    phone = next(device for device in runtime["supportedDeviceTypes"] if device["productFamily"] == "iPhone")
    simulator = output("xcrun", "simctl", "create", "Handy keyboard verification", phone["identifier"],
                       runtime["identifier"])
    try:
        run("xcrun", "simctl", "boot", simulator)
        run("xcrun", "simctl", "bootstatus", simulator, "-b")
        with tempfile.TemporaryDirectory(prefix="handy-keyboard-") as temp:
            verify(repo, evidence, Path(temp), simulator)
    finally:
        subprocess.run(["xcrun", "simctl", "shutdown", simulator], check=False)
        run("xcrun", "simctl", "delete", simulator)


if __name__ == "__main__":
    main()

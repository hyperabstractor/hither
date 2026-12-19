#!/usr/bin/env python3
"""Re-sign the committed Hither iOS build and update paired devices in place."""

import argparse
import fcntl
import json
import os
from pathlib import Path
import plistlib
import subprocess
import tempfile
from contextlib import contextmanager
from datetime import datetime, timezone


BUNDLE_ID = "dev.hither.viewer"
PROFILE_DIRECTORIES = (
    Path("Library/Developer/Xcode/UserData/Provisioning Profiles"),
    Path("Library/MobileDevice/Provisioning Profiles"),
)


def capture(command, timeout=30):
    return subprocess.run(
        command, check=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=timeout
    ).stdout


def read_profile(path):
    return plistlib.loads(capture(["/usr/bin/security", "cms", "-D", "-i", str(path)]))


def application_id(profile):
    return profile.get("Entitlements", {}).get("application-identifier", "").partition(".")[2]


@contextmanager
def refresh_profiles(backup):
    moved = []
    try:
        for directory in PROFILE_DIRECTORIES:
            for path in (Path.home() / directory).glob("*.mobileprovision"):
                try:
                    profile = read_profile(path)
                except (subprocess.SubprocessError, ValueError):
                    continue
                if application_id(profile) == BUNDLE_ID and profile["Entitlements"].get("get-task-allow"):
                    destination = backup / f"{len(moved)}.mobileprovision"
                    path.rename(destination)
                    moved.append((path, destination))
        yield
    finally:
        for original, saved in moved:
            if not original.exists():
                saved.rename(original)


def reachable_devices():
    listing = capture(["/usr/bin/xcrun", "devicectl", "list", "devices", "--json-output", "-"])
    return {
        device["hardwareProperties"]["udid"]
        for device in json.loads(listing)["result"]["devices"]
        if device.get("hardwareProperties", {}).get("reality") == "physical"
        and device["hardwareProperties"].get("udid")
        and device["connectionProperties"].get("pairingState") == "paired"
        and device["connectionProperties"].get("tunnelState") != "unavailable"
        and device["connectionProperties"].get("transportType")
    }


def archive_source(repo, scratch):
    source = scratch / "src"
    source.mkdir()
    archive = scratch / "source.tar"
    git = ["/usr/bin/git", "-C", str(repo)]
    revision = capture([*git, "rev-parse", "refs/heads/main"]).decode().strip()
    capture([*git, "archive", "-o", str(archive), revision])
    capture(["/usr/bin/tar", "-xf", str(archive), "-C", str(source)])


def build_app(scratch, destination, log):
    with log.open("a") as output, refresh_profiles(scratch):
        subprocess.run(
            [
                "/usr/bin/xcodebuild", "-project", str(scratch / "src/iOS/Hither.xcodeproj"),
                "-scheme", "Hither", "-configuration", "Debug",
                "-destination", f"platform=iOS,id={destination}",
                "-derivedDataPath", str(scratch / "build"),
                "-allowProvisioningUpdates", "-allowProvisioningDeviceRegistration", "-quiet", "build",
            ],
            check=True, stdout=output, stderr=subprocess.STDOUT, timeout=180,
        )
    app = scratch / "build/Build/Products/Debug-iphoneos/Hither.app"
    capture(["/usr/bin/codesign", "--verify", "--deep", "--strict", str(app)])
    return app


def device_command(verb, udid, target, log):
    result = subprocess.run(
        ["/usr/bin/xcrun", "devicectl", "device", *verb, "--device", udid, "--timeout", "20", str(target)],
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
    )
    with log.open("a") as output:
        output.write(result.stdout)
    return result


def expiry_text(expiry):
    return datetime.fromtimestamp(expiry, timezone.utc).astimezone().strftime("%b %d at %H:%M %Z")


def device_is_locked(udid):
    try:
        listing = capture([
            "/usr/bin/xcrun", "devicectl", "device", "info", "lockState", "--device", udid,
            "--timeout", "5", "--json-output", "-",
        ])
        return json.loads(listing)["result"].get("passcodeRequired", False)
    except (subprocess.SubprocessError, ValueError):
        return False


def renew(args):
    log = args.state_dir / "last-run.log"
    state_file = args.state_dir / "devices.json"
    installed = json.loads(state_file.read_text()) if state_file.exists() else {}
    available = reachable_devices()
    devices = [spec.split("=", 1) for spec in args.devices]
    for name, udid in devices:
        if udid not in available:
            print(f"{name}: offline. Connect it to the Mac’s Wi-Fi or plug it in.")
    ready = [(name, udid) for name, udid in devices if udid in available]
    if not ready:
        return

    with tempfile.TemporaryDirectory(prefix="build-", dir=args.state_dir) as directory:
        scratch = Path(directory)
        archive_source(args.repo, scratch)
        log.write_text("")
        profile = {}
        for name, udid in ready:
            if udid not in profile.get("ProvisionedDevices", []):
                profile = {}
                try:
                    app = build_app(scratch, udid, log)
                    profile = read_profile(app / "embedded.mobileprovision")
                except subprocess.CalledProcessError:
                    detail = log.read_text(errors="replace")
                    if any(message in detail for message in ("No Accounts", "Unable to log in", "Invalid credentials")):
                        print("Xcode needs you to sign in again under Xcode → Settings → Apple Accounts.")
                        return
                    print(f"{name}: signing or build failed. See {log} on the Mac.")
                    continue
            if udid not in profile.get("ProvisionedDevices", []):
                print(f"{name}: Xcode’s signing profile does not include this device.")
                continue
            expiry = int(profile["ExpirationDate"].replace(tzinfo=timezone.utc).timestamp())
            if application_id(profile) != BUNDLE_ID or expiry <= datetime.now(timezone.utc).timestamp():
                print(f"{name}: Xcode did not produce a valid Hither provisioning profile.")
                continue
            if expiry <= installed.get(udid, 0):
                print(f"{name}: Apple reused the profile. Already signed through {expiry_text(installed[udid])}.")
                continue
            if device_command(("install", "app"), udid, app, log).returncode != 0:
                print(f"{name}: install failed. Unlock it and try again. Details are in {log}.")
                continue
            installed[udid] = expiry
            updated = state_file.with_suffix(".tmp")
            updated.write_text(json.dumps(installed))
            os.replace(updated, state_file)
            if device_is_locked(udid):
                print(f"{name}: renewed through {expiry_text(expiry)}. Locked, so launch was skipped.")
                continue
            launch = device_command(("process", "launch"), udid, BUNDLE_ID, log)
            if launch.returncode == 0:
                print(f"{name}: renewed and launched. Expires {expiry_text(expiry)}.")
            elif "profile has not been explicitly trusted" in launch.stdout:
                print(f"{name}: installed through {expiry_text(expiry)}. Open Hither and approve developer trust if prompted.")
            else:
                print(f"{name}: installed through {expiry_text(expiry)}. Open Hither on the device to verify it.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument("--state-dir", type=Path, required=True)
    parser.add_argument("devices", nargs="+", metavar="NAME=UDID")
    args = parser.parse_args()
    if any(not all(spec.partition("=")) for spec in args.devices):
        parser.error("each device must be given as NAME=UDID")
    os.umask(0o077)
    args.state_dir.mkdir(mode=0o700, parents=True, exist_ok=True)
    with (args.state_dir / "lock").open("a") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            print("Hither renewal is already running.")
            return
        try:
            renew(args)
        except (subprocess.SubprocessError, OSError, ValueError) as error:
            print(f"Renewal could not finish. {error}")


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Launch the shipping UIKit game on a disposable iPhone simulator and capture its race."""
import json
import os
from pathlib import Path
import plistlib
import re
import shutil
import subprocess
import sys
import time


def simctl(*args):
    return subprocess.check_output(["xcrun", "simctl", *map(str, args)], text=True).strip()


def launch(device, bundle_id, config, report, label, marker):
    log = config / "Ogre.log"
    log.unlink(missing_ok=True)
    started = time.time()
    pid = int(simctl("launch", device, bundle_id).rsplit(":", 1)[1].strip())
    try:
        for _ in range(120):
            os.kill(pid, 0)
            if log.exists() and marker in log.read_text(errors="replace"):
                time.sleep(2)
                os.kill(pid, 0)
                simctl("io", device, "screenshot", report / f"{label}.png")
                return
            time.sleep(1)
        raise RuntimeError(f"Timed out waiting for {marker}")
    except (OSError, RuntimeError, subprocess.SubprocessError):
        reports = Path.home() / "Library/Logs/DiagnosticReports"
        for crash in reports.glob("StuntRally3*.ips"):
            if crash.stat().st_mtime >= started:
                shutil.copyfile(crash, report / f"{label}-{crash.name}")
        with (report / f"{label}-system.log").open("w") as out:
            subprocess.run(["xcrun", "simctl", "spawn", device, "log", "show",
                            "--style", "compact", "--last", "3m", "--predicate",
                            'process == "StuntRally3" OR eventMessage CONTAINS[c] "StuntRally3"'],
                           stdout=out, stderr=out, check=False)
        raise
    finally:
        if log.exists():
            shutil.copyfile(log, report / f"{label}-Ogre.log")
        subprocess.run(["xcrun", "simctl", "terminate", device, bundle_id], check=False)


app, report = (Path(arg).resolve() for arg in sys.argv[1:])
report.mkdir(parents=True, exist_ok=True)
with (app / "Info.plist").open("rb") as stream:
    bundle_id = plistlib.load(stream)["CFBundleIdentifier"]
runtimes = json.loads(simctl("list", "runtimes", "-j"))["runtimes"]
ios = max((r for r in runtimes if r["isAvailable"] and r["name"].startswith("iOS ")),
          key=lambda r: tuple(map(int, r["version"].split("."))))
phone = next(t for t in ios["supportedDeviceTypes"] if t["name"].startswith("iPhone"))
device = simctl("create", "Stunt Rally verification", phone["identifier"], ios["identifier"])
print(f'{phone["name"]}, {ios["name"]}, {device}', flush=True)
try:
    simctl("boot", device)
    simctl("bootstatus", device, "-b")
    simctl("install", device, app)
    home = Path(simctl("get_app_container", device, bundle_id, "data"))
    config = home / "Library/Application Support/stuntrally3/config"
    launch(device, bundle_id, config, report, "menu", "Init SR done")
    settings = config / "game.cfg"
    data, count = re.subn(r"(?m)^(autostart\s*=\s*)off\s*$", r"\g<1>on", settings.read_text())
    if count != 1:
        raise RuntimeError("Expected one autostart setting in the saved game configuration")
    settings.write_text(data)
    launch(device, bundle_id, config, report, "race", "Track ready: TestC1-Circle / HI")
finally:
    simctl("delete", device)

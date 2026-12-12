#!/usr/bin/env python3
"""Cold-start the built game, then load the staged HI/Circle race with its saved settings."""
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import time

app = Path(sys.argv[1]).resolve()
report = Path(sys.argv[2]).resolve()
report.mkdir(parents=True, exist_ok=True)
binary = app / "Contents/MacOS/StuntRally3"


def launch(home, label, marker):
    config = home / "Library/Application Support/stuntrally3/config"
    log_path = config / "Ogre.log"
    log_path.unlink(missing_ok=True)
    env = dict(os.environ, HOME=str(home))
    env.pop("STUNTRALLY3_DATA_ROOT", None)
    with (report / f"{label}-console.txt").open("w") as console:
        game = subprocess.Popen([binary], cwd=home, env=env, stdout=console, stderr=console)
        try:
            deadline = time.monotonic() + 120
            while time.monotonic() < deadline:
                if game.poll() is not None:
                    raise RuntimeError(f"{label} exited with {game.returncode} before {marker}")
                if log_path.exists() and marker in log_path.read_text(errors="replace"):
                    time.sleep(2)
                    if game.poll() is not None:
                        raise RuntimeError(f"{label} exited immediately after {marker}")
                    return
                time.sleep(1)
            raise RuntimeError(f"Timed out waiting for {marker}")
        finally:
            if game.poll() is None:
                game.terminate()
                try:
                    game.wait(timeout=8)
                except subprocess.TimeoutExpired:
                    game.kill()
                    game.wait()
            if log_path.exists():
                (report / f"{label}-Ogre.log").write_bytes(log_path.read_bytes())


with tempfile.TemporaryDirectory() as temp:
    home = Path(temp)
    launch(home, "menu", "Init SR done")
    settings = home / "Library/Application Support/stuntrally3/config/game.cfg"
    cfg, count = re.subn(r"(?m)^(autostart\s*=\s*)off\s*$", r"\g<1>on", settings.read_text())
    if count != 1:
        raise RuntimeError("Generated game.cfg has no unique autostart setting")
    settings.write_text(cfg)
    launch(home, "race", "Track ready: TestC1-Circle / HI")

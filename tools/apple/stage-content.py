#!/usr/bin/env python3
"""Stage the two sibling resource roots used by the native Apple port."""
import argparse
import os
from pathlib import Path
import re
import shutil
import tempfile

TRACKS = ("Test1-Flat", "TestC1-Circle", "For1-Slippery")
PROJECT = Path(__file__).resolve().parents[2]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("tracks", type=Path, help="checkout of stuntrally/tracks3")
    parser.add_argument("output", type=Path, help="new directory outside both source trees")
    args = parser.parse_args()
    tracks, output = args.tracks.resolve(), args.output.resolve()
    if output.exists() or any(root in (output, *output.parents) for root in (PROJECT, tracks)):
        parser.error("choose a new output directory outside the game and track checkouts")
    for name in TRACKS:
        if not (tracks / "_previews" / f"{name}.jpg").is_file():
            parser.error(f"missing _previews/{name}.jpg in {tracks}")
        for item in ("road.xml", "scene.xml", "heightmap.f32"):
            if not (tracks / name / item).is_file():
                parser.error(f"missing {name}/{item} in {tracks}")
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output.parent) as temp:
        stage = Path(temp) / "Resources"
        # Skip an optional nested tracks checkout, including its git metadata.
        shutil.copytree(PROJECT / "data", stage / "data", ignore=shutil.ignore_patterns(".git", "tracks"))
        shutil.copytree(PROJECT / "config", stage / "config")
        previews = stage / "data/tracks/_previews"
        previews.mkdir(parents=True)
        for name in TRACKS:
            shutil.copyfile(tracks / "_previews" / f"{name}.jpg", previews / f"{name}.jpg")
            shutil.copytree(tracks / name, stage / "data/tracks" / name)
        cfg = stage / "config/game-default.cfg"
        settings = cfg.read_text(encoding="utf-8")
        for key, value in (("track", "TestC1-Circle"), ("lens_flare", "off"), ("sunbeams", "off")):
            settings, changes = re.subn(rf"(?m)^{key} = [^\r\n]+$", f"{key} = {value}", settings)
            if changes != 1:
                raise ValueError(f"expected one setting named {key} in {cfg}")
        cfg.write_text(settings, encoding="utf-8")
        shutil.copyfile(PROJECT / "License.txt", stage / "License.txt")
        shutil.copyfile(tracks / "License.txt", stage / "data/tracks/License.txt")
        os.rename(stage, output)
    print(f"Staged HI / TestC1-Circle defaults and {len(TRACKS)} tracks in {output}")


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Build DiscordFix_<version>.zip from git-tracked files.

Excludes repo-only content: root archives, .github, scripts, .git.
Usage: python scripts/make_release.py --version 11.1
"""
import argparse
import subprocess
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--version", required=True)
    ap.add_argument("--out", default=None)
    args = ap.parse_args()

    files = subprocess.check_output(
        ["git", "ls-files", "-z"], cwd=ROOT
    ).decode("utf-8").split("\0")
    files = [f for f in files if f]

    def include(f):
        top = f.split("/")[0]
        if top in (".github", "scripts", ".git"):
            return False
        if "/" not in f and f.lower().endswith(".zip"):
            return False
        if f.startswith("utils/") and f.split("/")[-1] in (
            "github_token.txt", "best_preset.txt", "autoselect_report.txt",
            "quicksetup_report.txt", "quicksetup_winners.txt",
            "game_filter.enabled",
        ):
            return False
        if f.startswith("utils/test results/"):
            return False
        return True

    selected = sorted(f for f in files if include(f))
    out = Path(args.out) if args.out else ROOT / f"DiscordFix_{args.version}.zip"
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for f in selected:
            z.write(ROOT / f, f)
    print(f"{out.name}: {len(selected)} files, {out.stat().st_size / 1e6:.1f} MB")


if __name__ == "__main__":
    main()
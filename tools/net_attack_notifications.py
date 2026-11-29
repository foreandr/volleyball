"""Read and acknowledge Block Defense Lab net attack notifications."""

import argparse
import json
import os
import re
import time
from pathlib import Path


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--directory", type=Path,
        default=Path(os.environ["APPDATA"]) / "Godot" / "app_userdata" / "Volleyball" / "net_attack_notifications",
    )
    parser.add_argument("--ack")
    args = parser.parse_args()
    if args.ack:
        if not re.fullmatch(r"\d+-\d+", args.ack):
            parser.error("invalid notification ID")
        manifest = args.directory / f"{args.ack}.json"
        if manifest.exists():
            manifest.replace(manifest.with_suffix(".sent"))
        return

    for manifest in sorted(args.directory.glob("*.json")):
        details = json.loads(manifest.read_text(encoding="utf-8"))
        clip = details.get("clip")
        if clip and not Path(clip).is_file():
            if time.time() - manifest.stat().st_mtime < 30:
                continue
            details["clip"] = ""
        details["id"] = manifest.stem
        details["message"] = f'Hey, there was a hit in the net. Player #{details["jersey"]} · {details["recorded_at"]}.'
        print(json.dumps(details))


if __name__ == "__main__":
    main()

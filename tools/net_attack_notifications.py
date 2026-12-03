"""Read and acknowledge volleyball replay incident notifications."""

import argparse
import json
import os
import re
import time
from pathlib import Path

MESSAGES = {
    "hit_net": "Hey, there was a hit in the net.",
    "under_net": "Hey, a ball went under the net.",
    "soft_middle_wide": "Hey, a soft middle attack landed wide.",
    "defender_180": "Hey, a defender turned around on first touch.",
    "missed_set_attack": "Hey, a set went unplayed by its intended hitter.",
}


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
        if details.get("type") == "missed_perfect_dig":
            continue
        clip = details.get("clip")
        if clip and not Path(clip).is_file():
            if time.time() - manifest.stat().st_mtime < 30:
                continue
            details["clip"] = ""
        details["id"] = manifest.stem
        kind = details.get("type", "under_net" if details.get("reason") == "Under the net" else "hit_net")
        if kind == "manual_replay_report":
            details["message"] = f'Look at the last replay, something went wrong here. · {details["recorded_at"]}'
        else:
            message = MESSAGES[kind]
            details["message"] = f'{message} Player #{details["jersey"]} · {details["recorded_at"]}.'
        print(json.dumps(details))


if __name__ == "__main__":
    main()

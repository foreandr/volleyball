"""Run with python tools/test_swing.py from a Windows checkout. Requires Godot 4.6."""
import argparse
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]
USER_DIR = Path("Godot/app_userdata/Volleyball")
CHECKS = {
    "retreat_pin": "RETREAT contact true",
    "late_wrist": "PIN contact true",
    "career_studio_playback": "PASS drill and career final wrist poses include the equipped offset",
    "rojas_serve": "ROJAS 30/30",
    "career_serve_contact": "SERVE_CONTACT 12/12",
    "manual_serve_contact": "MANUAL_CONTACT 4/4",
    "career_pin_swings": "PASS career player and CPU used all four phases through contact",
    "career_swing_skills": "Career Arm swing sweep: 10/10 passed",
    "match_swing_coverage": "contacts without four recorded phases=0",
    "alternate_roster": "contacts without four recorded phases=0",
}


def verify_coverage(log):
    rows = []
    for line in log.splitlines():
        if line.startswith("SWING "):
            _, route, data = line.split(" ", 2)
            rows.append(dict(json.loads(data), route=route))
    # A free ball is legal, but cannot substitute for a previously exercised swing.
    for row in rows:
        route, tempo = row["route"], row["requested"]
        expected = (
            route == "left"
            or (route == "right" and (tempo != 0 or row["system"] or row["phase"] == "transition"))
            or (route == "middle" and row["system"])
            or (route == "pipe" and row["system"] and tempo <= int(row["phase"] == "receive"))
        )
        row["expected_contact"] = expected
    return rows


def run_check(name, engine, out, equipped):
    with tempfile.TemporaryDirectory(prefix="swing-qa-") as tmp:
        profile = Path(tmp) / USER_DIR
        profile.mkdir(parents=True)
        for path in equipped:
            shutil.copy2(path, profile)
        if name == "match_swing_coverage":
            # These are the athletes who produced the 38 reference contacts.
            shutil.copy2(ROOT / "tools/fixtures/swing_coverage_roster.cfg", profile / "block_defense_roster.cfg")
        env = dict(os.environ, APPDATA=tmp, SWING_TEST_USER_DIR=str(profile))
        script = "match_swing_coverage" if name == "alternate_roster" else name
        args = [str(engine), "--headless", "--path", str(ROOT), "--script",
                f"res://tools/check_{script}.gd", "--quit-after", "8000"]
        if name == "career_studio_playback":
            args += ["--", "--isolated-equipped-edit"]
        file = out / (name + ".log")
        timed_out = False
        with file.open("wb") as stream:
            try:
                code = subprocess.run(args, env=env, cwd=ROOT, stdout=stream,
                                      stderr=subprocess.STDOUT, timeout=600).returncode
            except subprocess.TimeoutExpired:
                code, timed_out = None, True
        log = file.read_text(encoding="utf8", errors="replace")
        diagnostics = [line for line in log.splitlines() if "SCRIPT ERROR:" in line or
                       line.startswith(("ERROR:", "WARNING:"))]
        shutdown = [line for line in diagnostics if "leaked at exit" in line or
                    "resources still in use at exit" in line or "was leaked." in line]
        errors = [line for line in diagnostics if line not in shutdown and
                  ("SCRIPT ERROR:" in line or line.startswith("ERROR:"))]
        ok = code == 0 and CHECKS[name] in log and not errors
        result = dict(check=name, passed=ok, exit_code=code, timeout=timed_out, errors=errors,
                      shutdown_diagnostics=shutdown, log=file.name)
        if script == "match_swing_coverage":
            rows = verify_coverage(log)
            result["scenarios"] = rows
            if name == "alternate_roster":
                for row in rows:
                    row["expected_contact"] = row["released"] >= 0
            roster = profile / "block_defense_roster.cfg"
            if roster.exists():
                shutil.copy2(roster, out / (name + "_roster.cfg"))
            missing = [row for row in rows if row["expected_contact"] and row["outcome"] != "contact"]
            result["passed"] &= len(rows) == 56 and not missing
            for row in missing:
                errors.append(f"{row['route']} {row['phase']}, in_system={row['system']}, "
                              f"tempo {row['requested']}: expected contact, got {row['outcome']}")
            result["contacts"] = sum(row["outcome"] == "contact" for row in rows)
            result["no_set_to_requested_hitter"] = sum(row["outcome"] == "no_pin_set" for row in rows)
        print(f"{'PASS' if result['passed'] else 'FAIL'}  {name}", flush=True)
        return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--engine", type=Path, default=ROOT / ".godot/runtime/VolleyballPractice.exe")
    parser.add_argument("--output", type=Path, help="New or empty directory for logs and report.json")
    parser.add_argument("--animations", type=Path,
                        help="Directory containing the equipped studio_active_*.cfg files")
    args = parser.parse_args()
    engine = args.engine.resolve()
    if not engine.is_file():
        parser.error("Pass --engine with the path to the Godot 4.6 executable")
    if args.animations is not None and not args.animations.is_dir():
        parser.error("Animation directory does not exist")
    animation_dir = args.animations if args.animations is not None else Path(os.environ["APPDATA"]) / USER_DIR
    out = args.output or Path(tempfile.mkdtemp(prefix="swing-results-"))
    out.mkdir(parents=True, exist_ok=True)
    if any(out.iterdir()):
        parser.error("Output directory must be empty")
    print(f"Results: {out.resolve()}", flush=True)
    snapshot = out / "animations"
    snapshot.mkdir()
    equipped = [Path(shutil.copy2(p, snapshot)) for p in sorted(animation_dir.glob("studio_active_*.cfg"))]
    with ThreadPoolExecutor(max_workers=2) as pool:
        results = list(pool.map(lambda name: run_check(name, engine, out, equipped), CHECKS))
    report = dict(date=datetime.now().astimezone().isoformat(), commit=subprocess.check_output(
        ["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip(), animations={
        p.name: hashlib.sha256(p.read_bytes()).hexdigest() for p in equipped}, checks=results)
    (out / "report.json").write_text(json.dumps(report, indent=2), encoding="utf8")
    return int(not all(r["passed"] for r in results))


if __name__ == "__main__":
    raise SystemExit(main())

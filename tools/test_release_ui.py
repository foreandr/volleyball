"""Run Windows menu input and layout checks in disposable profiles."""
import argparse
from collections import Counter
import json
import os
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--engine", type=Path, default=ROOT / ".godot/runtime/VolleyballPractice.exe")
    parser.add_argument("--output", type=Path)
    parser.add_argument("--render", action="store_true", help="Use the GPU and save screenshots.")
    parser.add_argument("--pack", type=Path, help="Load an exported PCK in the editor test engine from an empty working directory.")
    args = parser.parse_args()
    out = (args.output or Path(tempfile.mkdtemp(prefix="volleyball-ui-"))).resolve()
    out.mkdir(parents=True, exist_ok=True)
    if any(out.iterdir()):
        parser.error("Use a new or empty output directory")
    print(out, flush=True)
    cases = []
    for size in ["1280x720", "1024x768"]:
        folder = out / size
        folder.mkdir()
        with tempfile.TemporaryDirectory(prefix="volleyball-menu-test-") as tmp:
            env = dict(os.environ, APPDATA=tmp, VOLLEY_UI_PROFILE=str(Path(tmp)/"Godot/app_userdata/Volleyball"),
                       VOLLEY_UI_CAPTURES=str(folder), VOLLEY_UI_SIZE=size)
            command = [str(args.engine.resolve()), "--path", str(ROOT), "--windowed", "--resolution", size,
                       "--script", "res://tools/check_release_navigation.gd", "--quit-after", "12000"]
            if args.pack:
                command[1:3] = ["--main-pack", str(args.pack.resolve())]
                command[command.index("--script")+1] = str(ROOT/"tools/check_release_navigation.gd")
            if not args.render:
                command.append("--headless")
            log = folder / "run.log"
            with log.open("wb") as stream:
                try:
                    code = subprocess.run(command, cwd=tmp if args.pack else ROOT, env=env, stdout=stream, stderr=subprocess.STDOUT,
                                          timeout=420).returncode
                except subprocess.TimeoutExpired:
                    code = None
            lines = log.read_text(encoding="utf8", errors="replace").splitlines()
            result = next((json.loads(line[11:]) for line in lines if line.startswith("RELEASE_UI ")), {})
            errors = [line for line in lines if "SCRIPT ERROR:" in line]
            passed = code == 0 and bool(result) and not errors
            diagnostics = Counter(line.split("/root/")[0].rstrip() for line in lines if line.startswith("ERROR:"))
            cases.append(dict(resolution=size, passed=passed, exit_code=code, script_errors=errors,
                              runtime_diagnostics=diagnostics, **result))
            print(size, "PASS" if passed else "FAIL", flush=True)
    (out/"report.json").write_text(json.dumps(cases, indent=2), encoding="utf8")
    return int(not all(c["passed"] for c in cases))


if __name__ == "__main__":
    raise SystemExit(main())

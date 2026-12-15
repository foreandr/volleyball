"""Compare check_rally_fps.gd logs, including actual contacts from the setting trace.

For each RATE in 20, 30, 40, 60, 80 use disposable APPDATA under qa_live_perf:
Godot --headless --fixed-fps RATE --quit-after 6200 --log-file work/alignedRATE.log
      --script res://tools/check_rally_fps.gd -- RATE
Run this script from the checkout with those logs and profiles still present.
"""
import csv
import json
from pathlib import Path
import sys


def read_run(fps):
    lines = Path(f"work/aligned{fps}.log").read_text(encoding="utf8").splitlines()
    assert not any("SCRIPT ERROR" in line for line in lines)
    trials = [json.loads(line[5:]) for line in lines if line.startswith("GRID ")]
    assert len(trials) == 10
    trace = Path(next(line[11:] for line in lines if line.startswith("TRACE_PATH ")))
    releases = iter(json.loads(line)["data"] for line in trace.read_text(encoding="utf8").splitlines()
                    if '"attack_release"' in line)
    for i, (rate, case, jump, peak, events) in enumerate(trials):
        assert (rate, case) == (fps, i)
        spike = next((event for event in events if event[0] == "spike"), None)
        hit = next(releases) if spike else {}
        if spike:
            assert spike[1] == hit["hitter"]
        yield dict(fps=fps, case=case, jump_s=round(jump, 3), peak_mps=round(peak, 2),
                   hitter=hit.get("hitter"), simulation_s=spike[2] if spike else None,
                   display_s=round(spike[-1]/fps, 3) if spike else None,
                   kmh=spike[3] if spike else None, plan=hit.get("intended_shot"),
                   shot=hit.get("shot"), surface=hit.get("surface"), net=hit.get("net"),
                   block=any(e[5] for e in events), followup_pass=any(e[0]=="pass" for e in events))
    assert next(releases, None) is None


def main(rates):
    runs = [list(read_run(rate)) for rate in rates]
    with Path("work/fixed_results.csv").open("w", newline="", encoding="utf8") as output:
        writer = csv.DictWriter(output, fieldnames=runs[0][0])
        writer.writeheader()
        for run in runs:
            writer.writerows(run)
    for run in runs:
        first = run[0]
        assert first["surface"] == "Fingertip" and first["kmh"] > 50, first
        assert abs(first["display_s"] - first["simulation_s"]) <= 1 / first["fps"] + .001
        for a, b in zip(runs[0], run):
            for key in ("hitter", "plan", "shot", "surface", "block", "followup_pass"):
                assert a[key] == b[key], (key, a, b)
            if a["hitter"] is not None:
                # Display can be up to one frame later than the simulation event.
                assert abs(b["display_s"] - b["simulation_s"]) <= 1 / b["fps"] + .001, b
                assert abs(a["kmh"] - b["kmh"]) <= .5, (a, b)
                assert abs(a["simulation_s"] - b["simulation_s"]) < .018, (a, b)
        print(first["fps"], "FPS passed", len(run), "feeds")


if __name__ == "__main__":
    main([int(rate) for rate in sys.argv[1:]] or [20, 30, 40, 60, 80])

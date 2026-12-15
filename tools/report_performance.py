"""Summarize slow seconds from the game's rolling profiler and nearby Windows samples."""
import json
import os
import time
from collections import Counter
from pathlib import Path

logs = Path(os.environ["APPDATA"]) / "Godot/app_userdata/Volleyball/interaction_logs"


def load(name):
    for _ in range(5):
        try:
            return json.loads((logs / name).read_text(encoding="utf-8-sig"))
        except (OSError, ValueError):
            time.sleep(.1)
    return None


def live_report(samples):
    active = [s for s in samples if s.get("live_ticks", 0) > 30 and s["frames"]]
    if not active:
        return
    frames = sum(s["frames"] for s in active)
    ticks = sum(s["live_ticks"] for s in active)
    ms = sum(s["elapsed_ms"] for s in active)
    costs = Counter()
    for s in active:
        costs.update(s["exclusive_script_us"])
    print(f"Active rally intervals (>30 live ticks each), {ms/1000:.1f} s, {frames} frames")
    print(f"{1000*frames/ms:.1f} FPS, {ms/frames:.2f} ms/frame (80 FPS budget 12.50 ms), {ticks/frames:.2f} ticks/frame")
    if all("over_80fps_budget" in s for s in active):
        missed = sum(s["over_80fps_budget"] for s in active)
        print(f"{missed}/{frames} frames over budget")
    if all("gpu_ms_sum" in s for s in active):
        gpu = sum(s["gpu_ms_sum"] for s in active)
        print(f"GPU estimate {gpu/frames:.2f} ms/frame (may overlap CPU)")
    print("Exclusive script time in ms/frame")
    for name, us in costs.most_common(16):
        print(f"  {name:36} {us/frames/1000:6.2f}")


def summarize():
    game = load("performance_last_5_minutes.json") or {}
    machine = load("machine_last_5_minutes.json") or []
    samples = [s for s in game.get("samples", []) if s.get("unix_ms") and s["frames"]]
    if not samples:
        print("Waiting for timestamped samples from the updated game.")
        return
    print("Last game sample:", time.ctime(samples[-1]["unix_ms"] / 1000))
    live_report(samples)
    for scene in sorted({s["scene"] for s in samples}):
        subset = [s for s in samples if s["scene"] == scene]
        slow = [s for s in subset if s["elapsed_ms"] / s["frames"] > 1000 / 55]
        print(f"\n{scene}: {len(slow)}/{len(subset)} sampling intervals below 55 FPS")
        if not slow:
            continue
        frames = sum(s["frames"] for s in slow)
        wall = sum(s["elapsed_ms"] for s in slow) / frames
        totals = Counter()
        for s in slow:
            totals.update(s["exclusive_script_us"])
        print(f"Mean slow frame {wall:.1f} ms. Exclusive script costs (ms/frame):")
        for name, us in totals.most_common(10):
            print(f"  {name:36} {us / frames / 1000:6.2f}")
        print(f"  Outside script scopes or waiting     {max(0,wall-sum(totals.values())/frames/1000):6.2f}")
        for key in ("gpu_ms_sum", "render_cpu_ms_sum"):
            print(f"  {key.removesuffix('_sum')} (may overlap): {sum(s[key] for s in slow)/frames:.2f}")
        worst = max(slow, key=lambda s: s["max_frame_ms"])
        print(f"Worst frame {worst['max_frame_ms']:.1f} ms, interval p95 {worst['p95_frame_ms']:.1f} ms.")
        print("That frame, largest script scopes (ms):", [(k, round(v/1000, 2)) for k, v in Counter(worst.get("worst_frame_exclusive_us", {})).most_common(5)])
        nearby = [m for m in machine if m["game_pid"] == worst["pid"] and abs(m["unix_ms"]-worst["unix_ms"]) <= 6000]
        if nearby:
            m = min(nearby, key=lambda m: abs(m["unix_ms"]-worst["unix_ms"]))
            print("Nearby Windows sample:", m["system"])
            print("Top process CPU (% machine):", [(p["name"],p.get("cpu_pct")) for p in m["top"]["cpu_pct"]])
        else:
            print("No overlapping Windows sample for that hitch.")


if __name__ == "__main__":
    summarize()

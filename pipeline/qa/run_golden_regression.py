#!/usr/bin/env python3
"""
One-Click Golden Baseline Visual Regression Gate (pipeline/qa/run_golden_regression.py)

Sequentially re-captures every locked slice listed in qa/golden_baselines/manifest.json
on Metal/Forward+ and compares rendered frames pixel-by-pixel against locked Golden
Baselines via qa_pack_evidence.py --baseline-dir.

Usage:
  python3 -B pipeline/qa/run_golden_regression.py --suite all
  python3 -B pipeline/qa/run_golden_regression.py --suite poses
  python3 -B pipeline/qa/run_golden_regression.py --slice lingfeng_bow --slice lingfeng_glide
"""

import argparse
import json
import os
import shutil
import signal
import subprocess
import sys
import tempfile
import time
from pathlib import Path


def find_qa_pack_script() -> Path:
    candidates = [
        Path("/Users/ahoo/.agents/skills/game-studio-tools/scripts/qa_pack_evidence.py"),
        Path.home() / ".agents/skills/game-studio-tools/scripts/qa_pack_evidence.py",
    ]
    env_override = os.environ.get("GAME_STUDIO_QA_PACK", "")
    if env_override:
        candidates.insert(0, Path(env_override))
    for cand in candidates:
        if cand.is_file():
            return cand
    raise FileNotFoundError(f"qa_pack_evidence.py not found in {[str(c) for c in candidates]}")


def _run_godot_capture(godot_cmd: list[str], env: dict, timeout_s: int) -> tuple[int, str, str]:
    """Run a windowed Godot capture in its own process group with clean timeout kill + 1 retry on timeout."""
    last_err = ""
    for attempt in range(3):
        proc = subprocess.Popen(
            godot_cmd,
            env=env,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            start_new_session=True,
        )
        try:
            stdout, stderr = proc.communicate(timeout=timeout_s)
            return proc.returncode, stdout, stderr
        except subprocess.TimeoutExpired:
            try:
                os.killpg(proc.pid, signal.SIGKILL)
            except ProcessLookupError:
                pass
            proc.communicate()
            last_err = f"Timed out after {timeout_s}s (attempt {attempt + 1}/3)"
            time.sleep(0.5)
    return 124, "", last_err


def run_slice(
    repo_root: Path,
    qa_pack: Path,
    slice_cfg: dict,
    resolution: str,
    work_root: Path,
    max_diff_override: float | None,
    update_baselines: bool = False,
) -> dict:
    name = slice_cfg["name"]
    suite = slice_cfg["suite"]
    script = slice_cfg["script"]
    baseline_dir = (repo_root / slice_cfg["baseline_dir"]).resolve()
    max_diff = max_diff_override if max_diff_override is not None else float(slice_cfg.get("max_diff_pct", 1.0))

    capture_dir = work_root / name
    if capture_dir.exists():
        shutil.rmtree(capture_dir)
    capture_dir.mkdir(parents=True, exist_ok=True)
    report_json = work_root / f"{name}_qa_pack.json"

    t0 = time.monotonic()
    env = os.environ.copy()
    env["PYTHONDONTWRITEBYTECODE"] = "1"

    godot_cmd = [
        "godot",
        "--path", str(repo_root),
        "--windowed",
        "--resolution", resolution,
        "--fixed-fps", "60",
        "--script", script,
        "--",
        *slice_cfg.get("args", []),
        "--out", str(capture_dir),
    ]

    timeout_s = 50 if suite == "live" else 22
    rc, cap_out, cap_err = _run_godot_capture(godot_cmd, env, timeout_s)
    if rc != 0:
        return {
            "name": name,
            "suite": suite,
            "status": "CAPTURE_FAIL",
            "elapsed_s": round(time.monotonic() - t0, 2),
            "frames_compared": 0,
            "max_mae": None,
            "max_changed_pct": None,
            "threshold_pct": max_diff,
            "error": (cap_err or cap_out)[-600:].strip(),
        }

    if update_baselines:
        baseline_dir.mkdir(parents=True, exist_ok=True)
        updated = 0
        for png in sorted(capture_dir.glob("*.png")):
            shutil.copy2(png, baseline_dir / png.name)
            updated += 1
        return {
            "name": name,
            "suite": suite,
            "status": "UPDATED" if updated > 0 else "CAPTURE_FAIL",
            "elapsed_s": round(time.monotonic() - t0, 2),
            "frames_compared": updated,
            "max_mae": 0.0 if updated > 0 else None,
            "max_changed_pct": 0.0 if updated > 0 else None,
            "threshold_pct": max_diff,
        }

    pack_cmd = [
        sys.executable, "-B", str(qa_pack),
        str(capture_dir),
        "--baseline-dir", str(baseline_dir),
        "--max-diff-pct", str(max_diff),
        "--json", str(report_json),
    ]
    pack_proc = subprocess.run(pack_cmd, env=env, capture_output=True, text=True)

    compared = []
    missing = []
    if report_json.is_file():
        with open(report_json, "r", encoding="utf-8") as f:
            rep = json.load(f)
        for item in rep.get("baseline", []):
            if item.get("status") == "COMPARED":
                compared.append(item)
            else:
                missing.append(item.get("file", "?"))

    elapsed = round(time.monotonic() - t0, 2)
    if not compared:
        return {
            "name": name,
            "suite": suite,
            "status": "NO_BASELINE",
            "elapsed_s": elapsed,
            "frames_compared": 0,
            "max_mae": None,
            "max_changed_pct": None,
            "threshold_pct": max_diff,
            "error": f"No matching baseline frames in {baseline_dir} (missing={missing})",
        }

    max_mae = max(float(x["mae"]) for x in compared)
    max_changed = max(float(x["changed_pct"]) for x in compared)
    passed = (pack_proc.returncode == 0) and (max_changed <= max_diff)

    return {
        "name": name,
        "suite": suite,
        "status": "PASS" if passed else "REGRESSED",
        "elapsed_s": elapsed,
        "frames_compared": len(compared),
        "max_mae": round(max_mae, 3),
        "max_changed_pct": round(max_changed, 3),
        "threshold_pct": max_diff,
        "frames": compared,
    }


def main() -> int:
    repo_root = Path(__file__).resolve().parents[2]
    parser = argparse.ArgumentParser(description="Run Skywake Golden Baseline Visual Regression Gate")
    parser.add_argument("--manifest", default=str(repo_root / "qa/golden_baselines/manifest.json"))
    parser.add_argument("--suite", choices=["all", "poses", "motions", "live"], default="all")
    parser.add_argument("--slice", dest="slices", action="append", default=[], help="Filter specific slice name(s)")
    parser.add_argument("--max-diff-pct", type=float, default=None, help="Override max changed_pct threshold")
    parser.add_argument("--out-root", default="", help="Temporary capture root")
    parser.add_argument("--keep-captures", action="store_true", help="Keep rendered capture frames after run")
    parser.add_argument("--update-baselines", action="store_true", help="Explicitly overwrite baseline PNGs with verified fresh captures")
    parser.add_argument("--json", dest="json_out", default="", help="Write full regression report JSON")
    args = parser.parse_args()

    manifest_path = Path(args.manifest).resolve()
    with open(manifest_path, "r", encoding="utf-8") as f:
        manifest = json.load(f)

    qa_pack = find_qa_pack_script()
    resolution = manifest.get("resolution", "1280x720")

    requested_slices = set()
    for s in args.slices:
        for tok in s.split(","):
            if tok.strip():
                requested_slices.add(tok.strip())

    selected = []
    for entry in manifest.get("slices", []):
        if requested_slices:
            if entry["name"] in requested_slices:
                selected.append(entry)
        elif args.suite == "all" or entry["suite"] == args.suite:
            selected.append(entry)

    if not selected:
        print("GOLDEN_REGRESSION ERROR: No slices matched filter.", file=sys.stderr)
        return 1

    created_tmp = False
    if args.out_root:
        work_root = Path(args.out_root).resolve()
        work_root.mkdir(parents=True, exist_ok=True)
    else:
        work_root = Path(tempfile.mkdtemp(prefix="skywake_golden_reg_"))
        created_tmp = True

    print(f"=== SKYWAKE GOLDEN BASELINE REGRESSION ({len(selected)} slices | suite={args.suite}) ===")
    results = []
    t_all = time.monotonic()
    caff_proc = None
    if sys.platform == "darwin" and shutil.which("caffeinate"):
        caff_proc = subprocess.Popen(
            ["caffeinate", "-dimsu", "-w", str(os.getpid())],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
    try:
        for idx, entry in enumerate(selected, 1):
            print(f"[{idx:02d}/{len(selected):02d}] {entry['name']} ({entry['suite']}) ...", flush=True)
            res = run_slice(repo_root, qa_pack, entry, resolution, work_root, args.max_diff_pct, args.update_baselines)
            results.append(res)
            mae_s = f"{res['max_mae']:.3f}" if res["max_mae"] is not None else "N/A"
            pct_s = f"{res['max_changed_pct']:.3f}%" if res["max_changed_pct"] is not None else "N/A"
            print(
                f"       -> {res['status']} | frames={res['frames_compared']} "
                f"| max_MAE={mae_s} | max_changed={pct_s} (<= {res['threshold_pct']:.2f}%) | {res['elapsed_s']:.1f}s",
                flush=True,
            )
            if res.get("error"):
                print(f"          detail: {res['error']}", flush=True)
    finally:
        if caff_proc is not None:
            caff_proc.terminate()
        if created_tmp and not args.keep_captures:
            shutil.rmtree(work_root, ignore_errors=True)

    passed_n = sum(1 for r in results if r["status"] in ("PASS", "UPDATED"))
    failed_n = len(results) - passed_n
    total_s = round(time.monotonic() - t_all, 1)

    print("\n=== SUMMARY ===")
    print(f"{'Slice':<28} {'Suite':<8} {'Frames':>6} {'MaxMAE':>8} {'MaxDiff%':>9} {'Limit%':>7} {'Status':<10}")
    print("-" * 82)
    for r in results:
        mae_s = f"{r['max_mae']:.3f}" if r["max_mae"] is not None else "N/A"
        pct_s = f"{r['max_changed_pct']:.3f}%" if r["max_changed_pct"] is not None else "N/A"
        print(
            f"{r['name']:<28} {r['suite']:<8} {r['frames_compared']:>6} "
            f"{mae_s:>8} {pct_s:>9} {r['threshold_pct']:>6.2f}% {r['status']:<10}"
        )
    print("-" * 82)
    print(f"GOLDEN_REGRESSION {'PASS' if failed_n == 0 else 'FAIL'}: {passed_n}/{len(results)} passed ({total_s}s)")

    if args.json_out:
        out_p = Path(args.json_out).resolve()
        out_p.parent.mkdir(parents=True, exist_ok=True)
        with open(out_p, "w", encoding="utf-8") as f:
            json.dump(
                {
                    "suite": args.suite,
                    "passed": passed_n,
                    "failed": failed_n,
                    "total": len(results),
                    "elapsed_s": total_s,
                    "results": results,
                },
                f,
                indent=2,
            )

    return 0 if failed_n == 0 else 2


if __name__ == "__main__":
    sys.exit(main())

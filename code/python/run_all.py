"""Runs the pipeline in order. About 10 minutes on a laptop."""
import runpy
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
for script in ["01_build_policy.py", "02_build_yrbs.py", "03_descriptives.py", "04_ols.py",
               "05_weight_concern.py", "06_taxes_use.py", "07_event_study.py", "08_taxes_weight.py",
               "09_timing_appendix.py"]:
    t0 = time.time()
    print(f"\n=== {script}")
    runpy.run_path(str(HERE / script), run_name="__main__")
    print(f"    {time.time() - t0:.0f} s")

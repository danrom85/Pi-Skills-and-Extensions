#!/usr/bin/env python3
import importlib.util
import sys
import types
from pathlib import Path

rumps_stub = types.SimpleNamespace(App=object, Timer=object, MenuItem=object)
sys.modules.setdefault("rumps", rumps_stub)

MODULE_PATH = Path(__file__).resolve().parents[1] / "ollama_usage.py"
spec = importlib.util.spec_from_file_location("ollama_usage", MODULE_PATH)
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)

html = """
<html>
<body>
  <section>
    <h2>Session usage</h2>
    <p>18% used</p>
    <p>Resets in 4 hours</p>
  </section>
  <section>
    <h2>Weekly usage</h2>
    <p>36.5% used</p>
    <p>Resets in 3 days</p>
  </section>
  <p>Usage (Pro)</p>
</body>
</html>
"""

usage = module.OllamaUsageApp._parse_usage(html)
assert usage["plan"] == "Pro"
assert usage["session_percent"] == 18.0
assert usage["session_left_percent"] == 82.0
assert usage["session_resets_in"] == "4 hours"
assert usage["weekly_percent"] == 36.5
assert usage["weekly_left_percent"] == 63.5
assert usage["weekly_resets_in"] == "3 days"
print("PASS parse usage")

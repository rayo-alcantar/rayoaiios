"""Summarize Xcode errors in job names when CI log downloads are inaccessible."""
import json
import os
import re
from pathlib import Path

errors = []
for line in Path("build.log").read_text(errors="replace").splitlines():
    if "error:" not in line and "Test Case" not in line and "failed (" not in line:
        continue
    if "error:" not in line and "failed" not in line:
        continue
    message = re.sub(r"(/[^ :]+/)+", "", line.strip())
    message = re.sub(r"https?://\S+|[A-Za-z0-9_=-]{40,}", "[redacted]", message)
    if message and message not in errors:
        errors.append(message)
with open(os.environ["GITHUB_OUTPUT"], "a") as output:
    print("diagnostics=" + json.dumps([s[:210] for s in errors[:10]] or ["Inspect Xcode result bundle"]), file=output)

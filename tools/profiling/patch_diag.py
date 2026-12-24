"""Turn a copy of the source tree into a variant for the simulator's Watchface Diagnostics.

usage: patch_diag.py <source tree copy> seconds|full|minute      (called by build.sh --diag)

The diagnostics only time onPartialUpdate. For "full" and "minute" that method is made to run a
whole update, which is the only way to get Garmin's device-time estimate for those paths.
"""
import re
import sys
from pathlib import Path

tree, mode = Path(sys.argv[1]), sys.argv[2]
BODY = {"seconds": None,
        "full": "lastUpdate = null; onUpdate(dc); return;",
        "minute": "lastUpdate = null; lastSlowUpdate = null; onUpdate(dc); return;"}
if mode not in BODY:
    sys.exit("--diag takes one of: " + ", ".join(BODY))


def replace_once(path, pattern, replacement):
    text, n = re.subn(pattern, replacement, path.read_text(), count=1)
    if n != 1:
        sys.exit("patch_diag.py: %s no longer matches %r; update the pattern" % (path.name, pattern))
    path.write_text(text)


replace_once(tree / "resources/settings/properties.xml",
             r'(<property id="alwaysShowSeconds" type="boolean">)\w+(<)', r"\g<1>true\2")
if BODY[mode]:
    replace_once(tree / "source/Segment34View.mc",
                 r"(if\(!propAlwaysShowSeconds\) \{ return; \}\n\s*doesPartialUpdate = true;\n)",
                 r"\1        " + BODY[mode] + "\n")

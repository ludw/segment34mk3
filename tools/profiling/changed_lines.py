"""Which lines that differ from a git ref does compare.py actually execute?

usage: changed_lines.py <old build dir> <new build dir> [--base origin/main] [--count N]

A clean compare.py run proves nothing about code it never reached. This lists changed lines in
source/ that were not executed by the new build. The new build must match the working tree.
"""
import re
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import compare
import count
import vm
from prg import Prg


def changed(root, base):
    diff = subprocess.run(["git", "-C", root, "diff", "-U0", base, "--", "source"],
                          capture_output=True, text=True, check=True).stdout
    out, name = {}, None
    for line in diff.splitlines():
        if line.startswith("+++ "):
            name = line.split("/")[-1]
        m = re.match(r"@@ .* \+(\d+)(?:,(\d+))? @@", line)
        if m:
            start, num = int(m.group(1)), int(m.group(2) if m.group(2) is not None else 1)
            out.setdefault(name, set()).update(range(start, start + num))
    return out


def main():
    ap = count.parser(__doc__)
    ap.add_argument("old")
    ap.add_argument("new")
    ap.add_argument("--base", default="origin/main")
    ap.add_argument("--count", type=int, default=600)
    a = ap.parse_args()

    seen = {}
    init = vm.VM.__init__

    def recording_init(self, path, *args, **kw):
        init(self, path, *args, **kw)
        if Path(path).parent == Path(a.new):
            self.seen = seen.setdefault(path, set())

    vm.VM.__init__ = recording_init
    compare.main([a.old, a.new, "--root", a.root, "--api-db", a.api_db, "--count", str(a.count)])

    have, hit = {}, {}
    for path, pcs in seen.items():
        prg = Prg(path)
        for _pc, _parent, _symbol, filename, line in prg.pc_info:
            have.setdefault(filename, set()).add(line)
        for pc in pcs:
            info = prg.locate(pc)
            hit.setdefault(info[3], set()).add(info[4])
    for name, lines in changed(a.root, a.base).items():
        code = lines & have.get(name, set())
        miss = sorted(code - hit.get(name, set()))
        print("%-26s changed code lines: %3d  never executed: %s" % (name, len(code), miss or "none"))


if __name__ == "__main__":
    main()

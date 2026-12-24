"""Per-function timings from a simulator profiler log.

usage: analyze_prf.py <file.PRF> <prg it came from> [--natives]

Make the log with: build.sh <dir> --profile, then sim.sh profile. The .prg.debug.xml next to the
prg is needed. --natives also lists which function makes each native call.
"""
import statistics
import sys
from collections import Counter, defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from prf import records
from prg import Prg


def load(path, prg_path):
    p = Prg(prg_path)
    stack, calls = [], []
    it = records(path)
    next(it)                                        # header
    for r in it:
        t, pc, kind = r[1], r[2], r[3]
        if kind in (1, 2):                          # 1: native call, 2: bytecode call
            if 0x10000000 <= pc < 0x20000000:
                i = p.locate(pc)
                name = "%s.%s" % (i[1].rsplit("/", 1)[-1], i[2])
            else:
                name = "%s:%x" % ("native" if kind == 1 else "api", pc)
            stack.append([name, t, 0])
        elif kind == 3 and stack:
            name, start, child = stack.pop()
            dur = t - start
            if stack:
                stack[-1][2] += dur
            calls.append((name, dur, dur - child, [s[0] for s in stack]))
    return calls


def summarise(calls):
    """Time per screen update, split by kind of update."""
    kinds = defaultdict(list)
    pending = set()
    for name, dur, own, parents in calls:
        if any(x.endswith(".onUpdate") for x in parents):
            pending.add(name)
        if name.endswith(".onUpdate"):
            if "Segment34View.updateWeather" in pending:
                kinds["minute (weather+values+draw)"].append(dur)
            elif "Segment34View.computeDisplayValues" in pending:
                kinds["full (values+draw)"].append(dur)
            else:
                kinds["second (draw only)"].append(dur)
            pending = set()
        elif name.endswith(".onPartialUpdate"):
            kinds["partial"].append(dur)
            pending = set()
    return kinds


def natives(calls):
    """For each native or API function: how often an update calls it, and from where."""
    who, spent = defaultdict(Counter), Counter()
    updates = sum(1 for c in calls if c[0].endswith(".onUpdate")) or 1
    for name, dur, own, parents in calls:
        if name.startswith(("native:", "api:")) and any(p.endswith(".onUpdate") for p in parents):
            who[name][parents[-1].split(".")[-1]] += 1
            spent[name] += own
    print("native calls per onUpdate (address, calls, self time, callers):")
    for name, us in spent.most_common(16):
        n = sum(who[name].values())
        print("   %-18s %5.1f %6.1f us  %s" % (name, n / updates, us / updates,
                                              ", ".join("%s %.1f" % (k, v / updates)
                                                        for k, v in who[name].most_common(4))))


def main():
    args = [x for x in sys.argv[1:] if x != "--natives"]
    if len(args) != 2:
        sys.exit(__doc__)
    calls = load(args[0], args[1])
    for k, v in sorted(summarise(calls).items()):
        print("%-30s n=%4d  median %7.0f us  p25 %7.0f  p75 %7.0f" %
              (k, len(v), statistics.median(v), sorted(v)[len(v) // 4], sorted(v)[3 * len(v) // 4]))
    own = defaultdict(int)
    for name, dur, o, parents in calls:
        if any(x.endswith(".onUpdate") or x.endswith(".onPartialUpdate") for x in parents + [name]):
            own[name] += o
    tot = sum(own.values())
    print("self time inside updates: %.0f us total" % tot)
    for k, v in sorted(own.items(), key=lambda kv: -kv[1])[:16]:
        print("   %5.1f%%  %s" % (100 * v / tot, k))
    if "--natives" in sys.argv:
        natives(calls)


if __name__ == "__main__":
    main()

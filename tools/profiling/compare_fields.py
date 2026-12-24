"""Compare what ValueResolver returns for every field type code in two builds.

usage: compare_fields.py <old build dir> <new build dir>

compare.py only reaches the type codes its random settings pick; run this as well after touching
getValueByType. Raise TYPES when new type codes are added past its range.
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import count
from count import Run, SCENARIOS

TYPES = list(range(-3, 90)) + [100, 105, 999]
WIDTHS = (0, 2, 3, 4, 5, 10)
METHODS = ("getValueByType", "getValueByTypeWithUnit")


def table(build, root, api_db, sc):
    r = Run(build, root, api_db, sc)
    r.call("initialize")
    r.call("onShow")
    r.update()
    r.update()
    resolver = next(v for k, v in r.view.fields.items() if r.m.sym_name(k) == "resolver")
    out = {}
    for t in TYPES:
        for width in WIDTHS:
            for method in METHODS:
                try:
                    out[(method, t, width)] = repr(r.m.call(resolver, method, t, width))
                except Exception as e:  # noqa: BLE001 - both builds must fail the same way
                    out[(method, t, width)] = "ERR " + type(e).__name__ + str(e)[:80]
    return out


def main():
    ap = count.parser(__doc__)
    ap.add_argument("old")
    ap.add_argument("new")
    a = ap.parse_args()
    total = 0
    for name, sc in SCENARIOS.items():
        x, y = table(a.old, a.root, a.api_db, sc), table(a.new, a.root, a.api_db, sc)
        bad = [k for k in x if x[k] != y[k]]
        errors = sum(1 for v in y.values() if v.startswith("ERR"))
        print("%-15s %d calls, %d differences, %d errors" % (name, len(x), len(bad), errors))
        for k in bad[:10]:
            print("   ", k, x[k], "->", y[k])
        total += len(bad) + errors
    return 1 if total else 0


if __name__ == "__main__":
    sys.exit(main())

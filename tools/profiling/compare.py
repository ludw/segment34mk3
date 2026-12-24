"""Run two builds through identical random settings and sensor states, compare every screen.

usage: compare.py <old build dir> <new build dir> [--first SEED] [--count N]

Use it to show that an optimisation changed nothing visible: every draw call (with colour, pen and
clip) and the final Storage contents must match. 600 seeds take a few minutes. Exit status 1 means
a difference; the first ones are printed.
"""
import random
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import count
from count import Run

# set by main()
old_dir = new_dir = root = api = None
SETTINGS = []


def read_settings():
    """(property, type, list values) for every user setting, so new ones are fuzzed too."""
    SETTINGS.clear()
    for s in ET.parse(Path(root) / "resources/settings/settings.xml").getroot().iter("setting"):
        key = s.get("propertyKey", "").replace("@Properties.", "")
        cfg = s.find("settingConfig")
        SETTINGS.append((key, cfg.get("type"), [int(e.get("value")) for e in cfg.findall("listEntry")]))


GRAPH_CODES = list(range(100, 113))
THEME = "#000000,#FFFF00,#005555,#FFFF00,#FFFFFF,#005555,#55AAAA,#FFFF00,#AA8753,#00AAFF,#FFAA00,#00AAFF,#FFFFFF"


def rand_props(rng):
    p = {}
    for key, kind, values in SETTINGS:
        if kind == "list" and values:
            p[key] = rng.choice(values)
        elif kind == "boolean":
            p[key] = rng.random() < 0.5
    fmt = lambda: "".join(rng.choice("twpcfhgrumlsnox t w, %c") for _ in range(rng.randint(0, 10)))
    p["weatherFormat1"], p["weatherFormat2"] = fmt(), fmt()
    p["dateCustomFormat"] = "".join(rng.choice("abdmyYwWDMHj /-.") for _ in range(rng.randint(0, 9)))
    p["colorOverride"] = rng.choice(["", THEME])
    p["colorOverride2"] = rng.choice(["", THEME])
    p["tzName1"], p["tzName2"] = rng.choice(["", "nyc"]), rng.choice(["", "tok"])
    p["weekOffset"] = rng.randint(-1, 1)
    p["owmApiKey"] = rng.choice(["", "k"])
    # Make the expensive graph paths common.
    if rng.random() < 0.5:
        p["topPartShows"] = 2
    if rng.random() < 0.4:
        p["bottomFieldShows"] = rng.choice(GRAPH_CODES)
    if rng.random() < 0.15:
        p["bottomField2Shows"] = rng.choice(GRAPH_CODES)
    if rng.random() < 0.5:
        p["updateFreq"] = rng.choice([1, 5])
    return p


def maybe(rng, value, chance=0.2):
    return None if rng.random() < chance else value


def customise(rng, w):
    w.now += rng.randint(-200 * 86400, 200 * 86400)
    hour = w.now - w.now % 3600
    w.device_settings.update(notificationCount=rng.choice([0, 0, 3, 120]), phoneConnected=rng.random() < 0.8,
                             doNotDisturb=rng.random() < 0.3, alarmCount=rng.choice([0, 1, 4]),
                             distanceUnits=rng.randint(0, 1), temperatureUnits=rng.randint(0, 1),
                             is24Hour=rng.random() < 0.6)
    w.system_stats.update(battery=rng.uniform(1, 100), batteryInDays=rng.uniform(0, 30),
                          solarIntensity=rng.choice([None, 0, 55]), freeMemory=rng.choice([60000, 60000, 14000]))
    w.activity_info.update(steps=rng.randint(0, 40000), moveBarLevel=rng.randint(0, 5),
                           distance=rng.randint(0, 3000000), calories=rng.randint(0, 6000),
                           pushes=rng.choice([None, 250]))
    for k in list(w.complications):
        if rng.random() < 0.2:
            del w.complications[k]
        elif isinstance(w.complications[k], int):
            w.complications[k] = rng.randint(0, max(2 * w.complications[k], 100))
    w.live_info.update(currentHeartRate=maybe(rng, rng.randint(40, 190)))

    def sample():
        return rng.choice([None, 0, 255, 300, -4, -4.5, 12, 50, 51, 99.5, 100, rng.randint(0, 100),
                           rng.uniform(-30, 1200), rng.uniform(98000, 104000)])

    style = rng.random()
    n = rng.choice([1, 3, 20, 120, 200])
    if style < 0.05:
        w.sample_values = []
    elif style < 0.45:
        w.sample_values = [maybe(rng, rng.randint(0, 100), 0.15) for _ in range(n)]
    elif style < 0.6:
        w.sample_values = [maybe(rng, rng.uniform(98000, 104000), 0.05) for _ in range(n)]
    elif style < 0.75:
        w.sample_values = [sample() for _ in range(n)]
    for day in w.history:
        day["steps"] = maybe(rng, rng.choice([0, rng.randint(0, 30000)]))
        day["distance"] = maybe(rng, rng.choice([0, rng.randint(0, 3000000)]))

    def current():
        c = dict(observationLocationPosition=maybe(rng, (rng.uniform(-70, 70), rng.uniform(-180, 180)), 0.1),
                 condition=maybe(rng, rng.randint(0, 53)), highTemperature=maybe(rng, rng.randint(-20, 40)),
                 lowTemperature=maybe(rng, rng.randint(-30, 30)), precipitationChance=maybe(rng, rng.randint(0, 100)),
                 relativeHumidity=maybe(rng, rng.randint(0, 100)), temperature=maybe(rng, rng.randint(-30, 40)),
                 feelsLikeTemperature=maybe(rng, rng.uniform(-30, 40)), windBearing=maybe(rng, rng.randint(0, 359)),
                 windSpeed=maybe(rng, rng.uniform(0, 30)), uvIndex=maybe(rng, rng.uniform(0, 11)),
                 observationTime=hour - rng.choice([0, 600, 5000]))
        return c

    def forecast():
        step = rng.choice([3600, 10800])
        start = hour + rng.randint(-14, 3) * step
        out = []
        for i in range(rng.choice([1, 2, 6, 12, 24])):
            e = dict(forecastTime=start + step * i, condition=rng.randint(0, 53),
                     precipitationChance=maybe(rng, rng.randint(0, 100)), temperature=maybe(rng, rng.randint(-30, 40)),
                     windBearing=rng.randint(0, 359), windSpeed=rng.uniform(0, 30))
            if rng.random() < 0.8:
                e["uvIndex"] = rng.uniform(0, 11)
            out.append(e)
        return out

    w.current_conditions = None if rng.random() < 0.15 else current()
    if w.current_conditions is not None and w.current_conditions["observationLocationPosition"] is None:
        w.current_conditions["observationLocationPosition"] = (59.3, 18.0)
    w.hourly = [] if rng.random() < 0.1 else forecast()

    # What a background service or an earlier run would have left in Storage.
    if rng.random() < 0.7:
        cc = {k: v for k, v in current().items() if v is not None}
        if "observationLocationPosition" in cc:
            cc["observationLocationPosition"] = list(cc["observationLocationPosition"])
        cc["timestamp"] = w.now - rng.choice([0, 300, 3000, 4000, 20000, 100000, -500])
        if rng.random() < 0.4:
            cc["windGust"] = rng.uniform(0, 40)
        if rng.random() < 0.4:
            cc["precipitationAmount"] = rng.uniform(0, 5)
        if rng.random() < 0.5:
            cc["cityName"] = "Uppsala"
        w.storage["current_conditions"] = cc
    if rng.random() < 0.7:
        hf = forecast()
        for e in hf:
            if rng.random() < 0.5:
                e["windGust"] = rng.uniform(0, 40)
            if rng.random() < 0.5:
                e["precipitationAmount"] = rng.uniform(0, 5)
        w.storage["hourly_forecast"] = [{k: v for k, v in e.items() if v is not None} for e in hf]
    if rng.random() < 0.3:
        w.storage["rain_forecast"] = [rng.randint(0, 1), w.now + rng.randint(-3600, 100000), rng.randint(0, 100)]
    if rng.random() < 0.1:
        w.storage["wx_error"] = "OWM ERR 401"


_plain_make_world = count.make_world


def make_world(sc, root_):
    w = _plain_make_world(sc, root_)
    rng = random.Random(sc["seed"] * 7919 + 1)
    customise(rng, w)
    return w


def run(build, sc, seed):
    """Drive one build; return (screens, final storage, error)."""
    rng = random.Random(seed * 31 + 5)
    r = None
    try:
        r = Run(build, root, api, sc)
        w = r.w
        r.call("initialize")
        r.call("onShow")
        sleeping = False
        for _ in range(rng.randint(10, 22)):
            action = rng.random()
            if action < 0.12:
                sleeping = not sleeping
                r.call("onEnterSleep" if sleeping else "onExitSleep")
                r.update()
            elif action < 0.17:
                r.call("onShow")
                r.update()
            elif action < 0.3 and sleeping and r.partial:
                w.now += 1
                r.update("onPartialUpdate")
            else:
                w.now += rng.choice([1, 1, 1, 5, 60, 60, 61, 600, 3600, 30000])
                r.drift(1) if "STRESS" in w.complications else None
                r.update()
        return r.screens, repr(sorted(w.storage.items())), None
    except Exception as e:  # noqa: BLE001 - both builds must fail the same way
        return (r.screens if r else []), None, "%s: %s" % (type(e).__name__, str(e)[:160])


def main(argv=None):
    global old_dir, new_dir, root, api
    ap = count.parser(__doc__)
    ap.add_argument("old")
    ap.add_argument("new")
    ap.add_argument("--first", type=int, default=0)
    ap.add_argument("--count", type=int, default=600)
    a = ap.parse_args(argv)
    old_dir, new_dir, root, api = a.old, a.new, a.root, a.api_db
    read_settings()
    count.make_world = make_world

    bad = crashed = screens = drawops = 0
    for seed in range(a.first, a.first + a.count):
        rng = random.Random(seed)
        sc = dict(device=rng.choice(["fenix7", "fenix847mm"]), props=rand_props(rng), seed=seed)
        x, y = run(old_dir, sc, seed), run(new_dir, sc, seed)
        screens += len(x[0])
        drawops += sum(len(s[2]) for s in x[0])
        if x[2] or y[2]:
            crashed += 1
            if crashed <= 6:
                print("seed", seed, sc["device"], "old:", x[2], "| new:", y[2])
        if x != y:
            bad += 1
            if bad <= 6:
                report(seed, sc, x, y)
    print("seeds %d..%d: %d screens, %d draw ops compared; %d seeds differ; %d seeds raised"
          % (a.first, a.first + a.count - 1, screens, drawops, bad, crashed))
    return 1 if bad or crashed else 0


def report(seed, sc, a, b):
    print("DIFF seed", seed, sc["device"], len(a[0]), len(b[0]))
    for i, (x, y) in enumerate(zip(a[0], b[0])):
        if x == y:
            continue
        for j, (p, q) in enumerate(zip(x[2], y[2])):
            if p != q:
                print("   screen", i, x[0], "op", j, "\n      old", p, "\n      new", q)
                return
        print("   screen", i, "length", len(x[2]), len(y[2]))
        return
    if a[1] != b[1]:
        print("   storage differs")


if __name__ == "__main__":
    sys.exit(main())

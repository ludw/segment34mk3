"""Count the work the four profiling scenarios do in a build.

usage: count.py <build dir> [--against <older build dir>] [--top N] [--only <scenario>]

A build dir holds fenix7.prg and fenix847mm.prg, as made by build.sh. The figures are executed
bytecode instructions and calls into the Toybox API, not time: see LEARNINGS.md.
"""
import argparse
import os
import sys
from collections import Counter
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from vm import VM
from toybox import World, Dc

REPO = Path(__file__).resolve().parents[2]


def default_api_db():
    """api.db of the SDK that env.sh would use."""
    work = os.environ.get("CIQ_WORK") or str(Path.home() / ".ciq-profiling")
    return str(Path(os.environ.get("SDK") or Path(work) / "sdk") / "bin" / "api.db")


def parser(description):
    ap = argparse.ArgumentParser(description=description, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--root", default=str(REPO), help="source tree whose resources the mocks read")
    ap.add_argument("--api-db", default=default_api_db(), help="default: $SDK/bin/api.db")
    return ap

GLANCE_SECONDS = 8          # wrist raised: one onUpdate per second
SLEEP_MINUTES = 6           # minutes of low power measured per scenario
GLANCES_PER_HOUR = 6        # weighting used for the "typical hour" figure

THEME_STRING = "#000000,#FFFF00,#005555,#FFFF00,#FFFFFF,#005555,#55AAAA,#FFFF00,#AA8753,#00AAFF,#FFAA00,#00AAFF,#FFFFFF"

SCENARIOS = {
    "mip-default": dict(device="fenix7", props={}),
    "mip-loaded": dict(
        device="fenix7",
        device_settings=dict(notificationCount=3),
        owm=True,
        props=dict(topPartShows=2, histogramData=7, graphXAxisLabels=True, graphYAxisLabels=True,
                   alwaysShowSeconds=True, weatherProvider=1, nightColorTheme=1, nightThemeActivation=2,
                   dateFormat=1, icon1=7, icon2=5, rightBarShows=6, limitBarHeight=True,
                   stressDynamicColor=True, weatherFormat1="t f h w g p x", weatherFormat2="c, s l u m r n o",
                   fieldLayout=9, leftValueShows=58, middleValueShows=29, rightValueShows=15,
                   fourthValueShows=43, bottomFieldShows=100)),
    "amoled-default": dict(device="fenix847mm", props={}),
    "amoled-variant": dict(
        device="fenix847mm",
        props=dict(aodStyle=2, clockOutlineStyle=2, fontSize=1, colorTheme=30, colorOverride=THEME_STRING,
                   sunriseFieldShows=63, sunsetFieldShows=73, weatherLine1Shows=56, weatherLine2Shows=61,
                   leftValueShows=22, middleValueShows=25, rightValueShows=31, bottomFieldShows=10,
                   batteryVariant=1, icon1=8, icon2=3, dateFieldShows=-1)),
}


def make_world(sc, root):
    amoled = sc["device"] == "fenix847mm"
    w = World(root, props=sc["props"], amoled=amoled, size=454 if amoled else 260)
    w.device_settings.update(sc.get("device_settings", {}))
    if sc.get("owm"):
        hour = w.now - w.now % 3600
        cc = dict(w.current_conditions)
        cc["observationLocationPosition"] = list(cc["observationLocationPosition"])
        cc.update(timestamp=w.now - 600, cityName="Stockholm", windGust=8.1)
        w.storage["current_conditions"] = cc
        w.storage["hourly_forecast"] = [
            dict(forecastTime=hour + 3600 * (i + 1), condition=i % 3, precipitationChance=10 * (i % 8),
                 temperature=7 + i % 5, windBearing=200, windSpeed=3.5, uvIndex=1.0 + i % 4,
                 precipitationAmount=0.1 * (i % 4), windGust=6.0) for i in range(24)]
        w.storage["rain_forecast"] = [0, w.now + 7200, 60]
    return w


class Run:
    def __init__(self, builds, root, api_db, sc):
        self.w = make_world(sc, root)
        self.m = VM(str(Path(builds) / (sc["device"] + ".prg")), api_db, self.w)
        self.m.start()
        self.view = self.m.new_object(self.m.class_obj(self.m.prg.data_entries["globals/Segment34View"],
                                                       "Segment34View"))
        self.dc = Dc(self.w)
        self.amoled = sc["device"] == "fenix847mm"
        self.partial = bool(self.w.properties["alwaysShowSeconds"]) and not self.amoled
        self.screens = []
        self.phase = None
        self.instr, self.api, self.calls = {}, {}, Counter()

    def call(self, name, *args):
        m = self.m
        m.instr.clear()
        m.api.clear()
        try:
            m.call(self.view, name, *args)
        except Exception as e:
            raise RuntimeError("%s failed at %s: %s" % (name, getattr(e, "_where", "?"), e)) from e
        if self.phase:
            self.instr.setdefault(self.phase, Counter()).update(m.instr)
            self.api.setdefault(self.phase, Counter()).update(m.api)
            self.calls[self.phase + ":" + name] += 1

    def update(self, name="onUpdate"):
        self.dc.ops = []
        self.call(name, self.dc)
        self.screens.append((name, self.w.now, self.dc.ops))

    def drift(self, step):
        """Let the sensor readings move so caches cannot hide stale values."""
        self.w.activity_info["steps"] += 37 * step
        self.w.live_info["currentHeartRate"] = 60 + (self.w.now % 17)
        self.w.complications["STRESS"] = 30 + (self.w.now // 60) % 50

    def scenario(self):
        w = self.w
        self.call("initialize")
        self.call("onShow")
        for i in range(2):                      # warm up: load caches, not counted
            self.update()
            w.now += 1
        self.call("onEnterSleep")
        self.update()
        w.now = w.now - w.now % 60 + 60
        self.update()

        self.phase = "sleep"
        for _ in range(SLEEP_MINUTES):
            if self.partial:
                for _s in range(59):
                    w.now += 1
                    self.update("onPartialUpdate")
                w.now += 1
            else:
                w.now += 60
            self.drift(1)
            self.update()

        self.phase = "glance"
        w.now += 23
        self.drift(1)
        self.call("onExitSleep")
        for i in range(GLANCE_SECONDS):
            self.update()
            w.now += 1
            if i == 3:
                self.drift(1)
        self.call("onEnterSleep")
        self.update()
        self.phase = None
        return self

    def per_unit(self):
        """(instructions, api calls) for one glance and for one low-power minute."""
        g_i = sum(self.instr["glance"].values())
        g_a = sum(self.api["glance"].values())
        s_i = sum(self.instr["sleep"].values()) / SLEEP_MINUTES
        s_a = sum(self.api["sleep"].values()) / SLEEP_MINUTES
        return dict(glance_instr=g_i, glance_api=g_a, minute_instr=s_i, minute_api=s_a,
                    hour_instr=GLANCES_PER_HOUR * g_i + 60 * s_i,
                    hour_api=GLANCES_PER_HOUR * g_a + 60 * s_a)

    def hourly(self, table):
        out = Counter()
        for k, v in table["glance"].items():
            out[k] += v * GLANCES_PER_HOUR
        for k, v in table["sleep"].items():
            out[k] += v * 60 / SLEEP_MINUTES
        return out


def measure(build, root, api_db, sc):
    r = Run(build, root, api_db, sc).scenario()
    return r, r.per_unit()


def main():
    ap = parser(__doc__)
    ap.add_argument("build")
    ap.add_argument("--against", help="older build dir: also print the change per hour")
    ap.add_argument("--top", type=int, default=0, help="list the N functions and API calls that cost most")
    ap.add_argument("--only", choices=SCENARIOS)
    a = ap.parse_args()
    head = "%-15s %9s %7s %9s %7s %11s %9s" % ("scenario", "glance", "api", "lp-min", "api", "hour", "api")
    print(head + ("   hour vs older" if a.against else ""))
    for name, sc in SCENARIOS.items():
        if a.only and name != a.only:
            continue
        r, u = measure(a.build, a.root, a.api_db, sc)
        line = "%-15s %9d %7d %9d %7d %11d %9d" % (name, u["glance_instr"], u["glance_api"], u["minute_instr"],
                                                   u["minute_api"], u["hour_instr"], u["hour_api"])
        if a.against:
            old = measure(a.against, a.root, a.api_db, sc)[1]
            line += "   %+5.1f%% instr %+5.1f%% api" % tuple(
                100 * (u[k] - old[k]) / old[k] for k in ("hour_instr", "hour_api"))
        print(line)
        if a.top:
            hi, ha = r.hourly(r.instr), r.hourly(r.api)
            tot = sum(hi.values())
            for k, v in hi.most_common(a.top):
                print("      %5.1f%%  %s" % (100 * v / tot, k))
            print("      api calls per hour:", ", ".join("%s=%d" % (k, v) for k, v in ha.most_common(a.top)))


if __name__ == "__main__":
    main()

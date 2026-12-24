"""Python stand-ins for the parts of Toybox the watchface uses.

`World` holds everything a scenario can vary (time, settings, sensor data, weather).
The Dc stand-in records each drawing operation with the state in force, so two builds can be
compared for identical output.
"""
import calendar
import math
import re
import time as _time
import xml.etree.ElementTree as ET
from pathlib import Path

from vm import Char, Double, Host, Long, Method, Native, Obj, Sym, CIQError, equals, to_str, wrap32

DAY = 86400


def api(fn):
    return fn


class Box(Host):
    """A plain record, e.g. the result of ActivityMonitor.getInfo()."""

    def __init__(self, ciq_name, **kw):
        self.ciq_name = ciq_name
        self.__dict__.update(kw)


class HostClass(Host):
    """An API class that the app instantiates with `new`."""

    def __init__(self, ciq_name, factory, **const):
        self.ciq_name, self.factory = ciq_name, factory
        self.__dict__.update(const)

    def new(self):
        return self.factory()


class Iterator(Host):
    ciq_name = "Iterator"

    def __init__(self, items, **kw):
        self.items, self.i = items, 0
        self.__dict__.update(kw)

    def n_next(self):
        if self.i >= len(self.items):
            return None
        self.i += 1
        return self.items[self.i - 1]


class Moment(Host):
    ciq_name = "Moment"

    def __init__(self, v=0):
        self.v = int(v)

    def n_initialize(self, v):
        self.v = v

    def n_value(self):
        return self.v

    def n_add(self, d):
        return Moment(self.v + d.v)

    def n_subtract(self, o):
        if isinstance(o, Duration):
            return Moment(self.v - o.v)
        return Duration(abs(self.v - o.v))

    def n_lessThan(self, o):
        return self.v < o.v

    def n_greaterThan(self, o):
        return self.v > o.v


class Duration(Host):
    ciq_name = "Duration"

    def __init__(self, v=0):
        self.v = int(v)

    def n_initialize(self, v):
        self.v = v

    def n_value(self):
        return self.v

    def n_lessThan(self, o):
        return self.v < o.v

    def n_greaterThan(self, o):
        return self.v > o.v

    def n_add(self, o):
        return Duration(self.v + o.v)

    def n_subtract(self, o):
        return Duration(abs(self.v - o.v))


class Location(Host):
    ciq_name = "Location"

    def __init__(self, lat=0.0, lon=0.0):
        self.lat, self.lon = lat, lon

    def n_initialize(self, opts):
        vals = list(opts.values())
        self.lat, self.lon = float(vals[0]), float(vals[1])

    def n_toDegrees(self):
        return [Double(self.lat), Double(self.lon)]

    def n_toGeoString(self, fmt):
        return "33UUU 1234 5678"


class ComplicationId(Host):
    ciq_name = "Complications.Id"

    def __init__(self, t=None):
        self.t = t

    def n_initialize(self, t):
        self.t = t


class Resource(Host):
    ciq_name = "Resource"

    def __init__(self, name):
        self.name = name

    def __repr__(self):
        return "res:" + self.name


class Rid:
    def __init__(self, kind, name):
        self.kind, self.name = kind, name


class Gregorian(Host):
    ciq_name = "Gregorian"
    FORMAT_SHORT, FORMAT_MEDIUM, FORMAT_LONG = 0, 1, 2

    def __init__(self, world):
        self.world = world

    def _info(self, t, fmt):
        g = _time.gmtime(t)
        dow = (g.tm_wday + 1) % 7 + 1  # Sunday = 1
        month = g.tm_mon
        if fmt != 0:
            month = _time.strftime("%b", g)
            dow = _time.strftime("%a", g)
        return Box("Gregorian.Info", year=g.tm_year, month=month, day=g.tm_mday, hour=g.tm_hour,
                   min=g.tm_min, sec=g.tm_sec, day_of_week=dow)

    def n_info(self, moment, fmt):
        return self._info(moment.v + self.world.tz, fmt)

    def n_utcInfo(self, moment, fmt):
        return self._info(moment.v, fmt)

    def n_moment(self, opts):
        v = {self.world.vm.sym_name(k.id): x for k, x in opts.items()}
        t = calendar.timegm((v.get("year", 1970), v.get("month", 1), v.get("day", 1),
                             v.get("hour", 0), v.get("minute", 0), v.get("second", 0)))
        return Moment(t)


class TimeModule(Host):
    ciq_name = "Time"
    FORMAT_SHORT, FORMAT_MEDIUM, FORMAT_LONG = 0, 1, 2

    def __init__(self, world):
        self.world = world
        self.Gregorian = Gregorian(world)
        self.Moment = HostClass("Time.Moment", Moment)
        self.Duration = HostClass("Time.Duration", Duration)

    def n_now(self):
        return Moment(self.world.now)

    def n_today(self):
        t = self.world.now + self.world.tz
        return Moment(t - t % DAY - self.world.tz)


class SystemModule(Host):
    ciq_name = "System"
    UNIT_METRIC, UNIT_STATUTE = 0, 1

    def __init__(self, world):
        self.world = world

    def n_getDeviceSettings(self):
        return Box("DeviceSettings", **self.world.device_settings)

    def n_getSystemStats(self):
        return Box("Stats", **self.world.system_stats)

    def n_getClockTime(self):
        t = self.world.now + self.world.tz
        return Box("ClockTime", hour=t // 3600 % 24, min=t // 60 % 60, sec=t % 60, timeZoneOffset=self.world.tz)

    def n_println(self, s):
        print("println:", s)


class PropertiesModule(Host):
    ciq_name = "Properties"

    def __init__(self, world):
        self.world = world

    def n_getValue(self, k):
        return self.world.properties[k]

    def n_setValue(self, k, v):
        self.world.properties[k] = v


def deep_copy(v):
    if isinstance(v, list):
        return [deep_copy(x) for x in v]
    if isinstance(v, dict):
        return {k: deep_copy(x) for k, x in v.items()}
    return v


class StorageModule(Host):
    ciq_name = "Storage"

    def __init__(self, world):
        self.world = world

    def n_getValue(self, k):
        return deep_copy(self.world.storage.get(k))

    def n_setValue(self, k, v):
        self.world.storage[k] = deep_copy(v)

    def n_deleteValue(self, k):
        self.world.storage.pop(k, None)


class ApplicationModule(Host):
    ciq_name = "Application"

    def __init__(self, world):
        self.world = world
        self.Properties = PropertiesModule(world)
        self.Storage = StorageModule(world)

    def n_loadResource(self, rid):
        return self.world.load_resource(rid)


class WatchUiModule(Host):
    ciq_name = "WatchUi"

    def __init__(self, world):
        self.world = world

    def n_loadResource(self, rid):
        return self.world.load_resource(rid)

    def n_requestUpdate(self):
        pass


class GraphicsModule(Host):
    ciq_name = "Graphics"
    COLOR_TRANSPARENT = -1
    COLOR_BLACK, COLOR_WHITE = 0, 0xFFFFFF
    TEXT_JUSTIFY_RIGHT, TEXT_JUSTIFY_CENTER, TEXT_JUSTIFY_LEFT, TEXT_JUSTIFY_VCENTER = 0, 1, 2, 4


class ActivityMonitorModule(Host):
    ciq_name = "ActivityMonitor"
    INVALID_HR_SAMPLE = 255

    def __init__(self, world):
        self.world = world

    def n_getInfo(self):
        return Box("ActivityMonitor.Info", **self.world.activity_info)

    def n_getHistory(self):
        return [Box("ActivityMonitor.History", **d) for d in self.world.history]

    def n_getHeartRateHistory(self, n, newest):
        return Iterator([Box("HeartRateSample", heartRate=61)])


class ActivityModule(Host):
    ciq_name = "Activity"
    SPORT_RUNNING, SPORT_CYCLING, SPORT_SWIMMING = 1, 2, 5

    def __init__(self, world):
        self.world = world

    def n_getActivityInfo(self):
        return Box("Activity.Info", **self.world.live_info)


class ComplicationsModule(Host):
    ciq_name = "Complications"

    def __init__(self, world):
        self.world = world
        names = ["INVALID", "BATTERY", "DATE", "STEPS", "TRAINING_STATUS", "STRESS", "BODY_BATTERY",
                 "SLEEP_SCORE", "WEEKLY_RUN_DISTANCE", "WEEKLY_BIKE_DISTANCE", "ALTITUDE", "RECOVERY_TIME",
                 "CALENDAR_EVENTS", "PULSE_OX"]
        for i, n in enumerate(names):
            setattr(self, "COMPLICATION_TYPE_" + n, i)
        self.Id = HostClass("Complications.Id", ComplicationId)

    def _make(self, t):
        for n in dir(self):
            if n.startswith("COMPLICATION_TYPE_") and getattr(self, n) == t:
                key = n[len("COMPLICATION_TYPE_"):]
                return Box("Complication", value=self.world.complications.get(key), shortLabel=None,
                           complicationId=ComplicationId(t), n_getType=lambda t=t: t)

    def n_getComplication(self, cid):
        return self._make(cid.t)

    def n_getComplications(self):
        return Iterator([Box("Complication", value=None, shortLabel=lbl, complicationId=ComplicationId(t),
                             n_getType=lambda t=t: t)
                         for t, lbl in [(3, None), (5, None), (0, "CGM"), (0, "CGM Age")]])


class WeatherModule(Host):
    ciq_name = "Weather"

    def __init__(self, world):
        self.world = world

    def n_getCurrentConditions(self):
        c = self.world.current_conditions
        if c is None:
            return None
        d = dict(c)
        d["observationLocationPosition"] = Location(*d["observationLocationPosition"])
        d["observationTime"] = Moment(d["observationTime"])
        return Box("CurrentConditions", **d)

    def n_getHourlyForecast(self):
        out = []
        for f in self.world.hourly:
            d = dict(f)
            d["forecastTime"] = Moment(d["forecastTime"])
            out.append(Box("HourlyForecast", **d))
        return out

    def n_getDailyForecast(self):
        return []

    def n_getSunrise(self, loc, moment):
        t = moment.v + self.world.tz
        return Moment(t - t % DAY + 7 * 3600 + 13 * 60 - self.world.tz)

    def n_getSunset(self, loc, moment):
        t = moment.v + self.world.tz
        return Moment(t - t % DAY + 17 * 3600 + 41 * 60 - self.world.tz)


class UserProfileModule(Host):
    ciq_name = "UserProfile"
    GENDER_FEMALE, GENDER_MALE = 0, 1

    def __init__(self, world):
        self.world = world

    def n_getProfile(self):
        return Box("Profile", **self.world.profile)

    def n_getUserActivityHistory(self):
        items = []
        for i, (sport, dist) in enumerate([(1, 8000.0), (2, 25000.0), (1, 5000.0), (5, 1500.0)]):
            items.append(Box("UserActivity", startTime=Moment(self.world.now - (i * 3 + 1) * DAY),
                             distance=dist, type=sport))
        return Iterator(items)


class SensorHistoryModule(Host):
    ciq_name = "SensorHistory"
    ORDER_NEWEST_FIRST, ORDER_OLDEST_FIRST = 0, 1

    def __init__(self, world):
        self.world = world

    def _iter(self, opts, base, amp):
        period = None
        for k, v in opts.items():
            if self.world.vm.sym_name(k.id) == "period":
                period = v.v if isinstance(v, Duration) else v
        if period == 1:
            return Iterator([Box("Sample", when=Moment(self.world.now), data=base)])
        override = getattr(self.world, "sample_values", None)
        if override is not None:
            if not override:
                return Iterator([], n_getMin=lambda: None, n_getMax=lambda: None,
                                n_getNewestSampleTime=lambda: None, n_getOldestSampleTime=lambda: None)
            n = len(override)
            samples = [Box("Sample", when=Moment(self.world.now - period + int((i + 1) * period / n)),
                           data=v) for i, v in enumerate(override)]
            real = [v for v in override if v is not None]
            lo, hi = (min(real), max(real)) if real else (None, None)
            return Iterator(samples, n_getMin=lambda: lo, n_getMax=lambda: hi,
                            n_getNewestSampleTime=lambda: samples[-1].when,
                            n_getOldestSampleTime=lambda: samples[0].when)
        n = self.world.history_samples
        samples = [Box("Sample", when=Moment(self.world.now - period + int((i + 1) * period / n)),
                       data=base + amp * math.sin(i / 9.0)) for i in range(n)]
        lo = min(s.data for s in samples)
        hi = max(s.data for s in samples)
        return Iterator(samples, n_getMin=lambda: lo, n_getMax=lambda: hi,
                        n_getNewestSampleTime=lambda: samples[-1].when,
                        n_getOldestSampleTime=lambda: samples[0].when)

    def n_getBodyBatteryHistory(self, o):
        return self._iter(o, 60.0, 30.0)

    def n_getElevationHistory(self, o):
        return self._iter(o, 420.0, 60.0)

    def n_getHeartRateHistory(self, o):
        return self._iter(o, 72, 14)

    def n_getOxygenSaturationHistory(self, o):
        return self._iter(o, 95, 3)

    def n_getPressureHistory(self, o):
        return self._iter(o, 101300.0, 250.0)

    def n_getStressHistory(self, o):
        return self._iter(o, 40, 25)

    def n_getTemperatureHistory(self, o):
        return self._iter(o, 22.0, 2.0)


class LangModule(Host):
    ciq_name = "Lang"

    def __init__(self):
        self.Number = Box("Lang.Number")


class MathModule(Host):
    ciq_name = "Math"
    PI = math.pi

    def n_round(self, x):
        return float(math.floor(x + 0.5)) if isinstance(x, float) else x

    def n_floor(self, x):
        return float(math.floor(x)) if isinstance(x, float) else x

    def n_ceil(self, x):
        return float(math.ceil(x)) if isinstance(x, float) else x

    def n_sqrt(self, x):
        return math.sqrt(x)

    def n_sin(self, x):
        return math.sin(x)

    def n_cos(self, x):
        return math.cos(x)

    def n_acos(self, x):
        return math.acos(x)

    def n_atan2(self, y, x):
        return math.atan2(y, x)


class PositionModule(Host):
    ciq_name = "Position"
    GEO_MGRS = 3

    def __init__(self):
        self.Location = HostClass("Position.Location", Location)


class ViewSuper(Host):
    ciq_name = "WatchFace"

    def __init__(self):
        setattr(self, "n_<init>", lambda: None)
        self.n_initialize = lambda: None


class Dc(Host):
    """Records drawing operations together with the colour, pen and clip in force."""
    ciq_name = "Dc"

    def __init__(self, world):
        self.world = world
        self.fg, self.bg, self.pen, self.clip = 0, 0, 1, None
        self.ops = []

    def n_setColor(self, fg, bg):
        self.fg, self.bg = fg, bg

    def n_setPenWidth(self, w):
        self.pen = w

    def n_setClip(self, x, y, w, h):
        self.clip = (x, y, w, h)

    def n_clearClip(self):
        self.clip = None

    def n_clear(self):
        self.ops.append(("clear", self.bg, self.clip))

    def n_drawText(self, x, y, font, text, justify):
        text = to_str(text) if text is not None else None
        if text:  # drawing an empty string changes no pixels
            self.ops.append(("text", x, y, font.name, text, justify, self.fg, self.clip))

    def n_drawBitmap(self, x, y, bmp):
        self.ops.append(("bitmap", x, y, bmp.name, self.clip))

    def n_fillRectangle(self, x, y, w, h):
        self.ops.append(("rect", x, y, w, h, self.fg, self.clip))

    def n_drawLine(self, x1, y1, x2, y2):
        self.ops.append(("line", x1, y1, x2, y2, self.fg, self.pen, self.clip))

    def n_getTextWidthInPixels(self, text, font):
        return 11 * len(text)


class World:
    def __init__(self, root, props=None, now=None, amoled=False, size=260):
        root = Path(root)
        self.vm = None
        self.tz = 3600
        # Wed 2026-03-18 14:07:23 local
        self.now = now if now is not None else calendar.timegm((2026, 3, 18, 13, 7, 23))
        self.strings = {e.get("id"): (e.text or "") for e in
                        ET.parse(root / "resources/strings/strings.xml").getroot().iter("string")}
        self.properties = {}
        for e in ET.parse(root / "resources/settings/properties.xml").getroot().iter("property"):
            t, raw = e.get("type"), e.text or ""
            self.properties[e.get("id")] = (int(raw) if t == "number" else
                                            raw == "true" if t == "boolean" else raw)
        self.properties.update(props or {})
        self.storage = {}
        self.history_samples = 120
        self.device_settings = dict(screenWidth=size, screenHeight=size, requiresBurnInProtection=amoled,
                                    is24Hour=True, distanceUnits=0, temperatureUnits=0, alarmCount=1,
                                    notificationCount=0, phoneConnected=True, doNotDisturb=False,
                                    systemLanguage=0)
        self.system_stats = dict(battery=73.4, batteryInDays=12.4, freeMemory=60000, solarIntensity=20)
        self.activity_info = dict(steps=6421, stepGoal=9000, distance=512300, calories=1650,
                                  floorsClimbed=7, floorsClimbedGoal=10, metersClimbed=21.0,
                                  activeMinutesWeek=Box("ActiveMinutes", total=142, moderate=100, vigorous=21),
                                  activeMinutesDay=Box("ActiveMinutes", total=31, moderate=21, vigorous=5),
                                  activeMinutesWeekGoal=150, moveBarLevel=2, respirationRate=14, pushes=None)
        self.history = [dict(steps=7000 + 500 * i, distance=400000 + 20000 * i,
                             activeMinutes=Box("ActiveMinutes", total=20 + i, moderate=10, vigorous=i))
                        for i in range(7)]
        self.live_info = dict(currentHeartRate=64, currentLocation=None, currentLocationAccuracy=None,
                              rawAmbientPressure=101250.0, meanSeaLevelPressure=101600.0)
        self.profile = dict(birthYear=1985, weight=78000, height=180, gender=1, wakeTime=Duration(7 * 3600),
                            sleepTime=Duration(23 * 3600), restingHeartRate=52, vo2maxRunning=48,
                            vo2maxCycling=45)
        self.complications = {"STRESS": 34, "BODY_BATTERY": 58, "SLEEP_SCORE": 81, "TRAINING_STATUS": "productive",
                              "ALTITUDE": 412, "RECOVERY_TIME": 780, "CALENDAR_EVENTS": "9:30",
                              "PULSE_OX": 97, "WEEKLY_RUN_DISTANCE": 13000, "WEEKLY_BIKE_DISTANCE": 25000}
        hour = self.now - self.now % 3600
        self.current_conditions = dict(observationLocationPosition=(59.33, 18.07), condition=1,
                                       highTemperature=9, lowTemperature=2, precipitationChance=20,
                                       relativeHumidity=61, temperature=7, feelsLikeTemperature=4.5,
                                       windBearing=225, windSpeed=4.6, uvIndex=2.0, observationTime=hour)
        self.hourly = [dict(forecastTime=hour + 3600 * (i + 1), condition=(i % 3), precipitationChance=10 * (i % 8),
                            temperature=7 + i % 5, windBearing=200, windSpeed=3.5, uvIndex=1.0 + i % 4)
                       for i in range(12)]
        self.modules = {
            "Toybox_Time": TimeModule(self), "Toybox_System": SystemModule(self),
            "Toybox_Application": ApplicationModule(self), "Toybox_WatchUi": WatchUiModule(self),
            "Toybox_Graphics": GraphicsModule(), "Toybox_ActivityMonitor": ActivityMonitorModule(self),
            "Toybox_Activity": ActivityModule(self), "Toybox_Complications": ComplicationsModule(self),
            "Toybox_Weather": WeatherModule(self), "Toybox_UserProfile": UserProfileModule(self),
            "Toybox_SensorHistory": SensorHistoryModule(self), "Toybox_Math": MathModule(),
            "Toybox_Position": PositionModule(), "Toybox_Lang": LangModule(),
        }
        self.modules["Toybox_Time_Gregorian"] = self.modules["Toybox_Time"].Gregorian
        self.modules["Toybox_Application_Properties"] = self.modules["Toybox_Application"].Properties
        self.modules["Toybox_Application_Storage"] = self.modules["Toybox_Application"].Storage

    # ---- hooks used by the VM ----
    def module(self, name):
        return self.modules.get(name)

    def toplevel(self, name):
        short = name.replace("Toybox_", "")
        if name in self.modules:
            return self.modules[name]
        if "Toybox_" + short in self.modules:
            return self.modules["Toybox_" + short]
        if short == "Toybox":
            return Box("Toybox", **{k[7:]: v for k, v in self.modules.items()})
        if short.endswith("WatchFace"):
            return ViewSuper()
        return None

    def superclass_of(self, obj):
        return ViewSuper()

    def isa(self, v, cls):
        if cls is self.modules["Toybox_Lang"].Number:
            return type(v) is int
        raise NotImplementedError("instanceof %s" % cls.ciq_name)

    def bind_resources(self):
        """Give every Rez id a distinct value, as the firmware does at app load."""
        vm = self.vm
        rez = vm.member(vm.globals, vm.prg.sym_ids["Rez"])[0]
        for kind in ("Strings", "Fonts", "Drawables"):
            mod = vm.member(rez, vm.prg.sym_ids[kind])[0]
            for sym in list(mod.fields):
                mod.fields[sym] = Rid(kind, vm.sym_name(sym))

    def load_resource(self, rid):
        if rid.kind == "Strings":
            return self.strings[rid.name]
        return Resource(rid.name)

    # ---- methods on strings, numbers, arrays, dictionaries ----
    def builtin(self, target, name):
        key = "%s.%s" % (type(target).__name__, name)
        if isinstance(target, str):
            table = {
                "length": lambda: len(target),
                "substring": lambda a, b=None: target[a:b] if 0 <= a <= len(target) else None,
                "find": lambda s: target.find(s) if s in target else None,
                "toUpper": lambda: target.upper(),
                "toLower": lambda: target.lower(),
                "equals": lambda o: equals(target, o),
                "toNumber": lambda: _to_number(target, 10),
                "toLong": lambda: _to_number(target, 10),
                "toNumberWithBase": lambda base: _to_number(target, base),
                "toFloat": lambda: float(target),
                "toString": lambda: target,
                "hashCode": lambda: hash(target) & 0x7FFFFFFF,
            }
        elif isinstance(target, (int, float)) and not isinstance(target, bool):
            table = {
                "format": lambda f: _format(f, target),
                "toString": lambda: to_str(target),
                "toNumber": lambda: int(target),
                "toLong": lambda: Long(int(target)),
                "toFloat": lambda: float(target),
                "toDouble": lambda: Double(target),
                "toChar": lambda: Char(chr(int(target))),
                "equals": lambda o: equals(target, o),
                "abs": lambda: abs(target),
            }
        elif isinstance(target, list):
            table = {
                "size": lambda: len(target),
                "add": lambda v: (target.append(v), target)[1],
                "slice": lambda a, b: target[a:b],
                "indexOf": lambda v: target.index(v) if v in target else -1,
            }
        elif isinstance(target, dict):
            table = {
                "get": lambda k: target.get(k),
                "put": lambda k, v: target.__setitem__(k, v),
                "hasKey": lambda k: k in target,
                "size": lambda: len(target),
                "keys": lambda: list(target.keys()),
                "values": lambda: list(target.values()),
                "remove": lambda k: target.pop(k, None),
            }
        else:
            raise KeyError("no method %s on %r" % (name, target))
        return Native(table[name], key)


def _to_number(s, base):
    try:
        return int(s, base)
    except ValueError:
        m = re.match(r"\s*-?\d+", s)
        return int(m.group()) if m and base == 10 else None


def _format(fmt, v):
    def one(m):
        flags, conv = m.group(1), m.group(2)
        val = v
        if conv in "dxX":
            val = int(v)
        if conv == "f" and not isinstance(v, float):
            val = float(v)
        return ("%" + flags + conv) % val
    return re.sub(r"%([-+ #0-9.]*)([dfxXs])", one, fmt)

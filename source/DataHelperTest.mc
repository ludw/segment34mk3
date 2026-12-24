import Toybox.Application;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Test;
import Toybox.Time;

// Unit tests for DataHelper: the parts that do not just pass a sensor reading through.
// Run with: monkeyc --unit-test -d fenix7

// DataHelper with its internals reachable
(:test)
class ExposedDataHelper extends DataHelper {
    function initialize() { DataHelper.initialize(); }
    function trendArrow(trend as String) as String { return convertCgmTrendToArrow(trend); }
    function vo2Trend(value as Number) as String { return getVo2Trend("vo2run_hist", value); }

    // Distances as if the activity history had just been read
    function setActivityDistances(run as Number, bike as Number, swim as Number, month as Number, days28 as Number) as Void {
        _cachedRunDist7Days = run;
        _cachedBikeDist7Days = bike;
        _cachedSwimDist7Days = swim;
        _cachedRunDistMonth = month;
        _cachedRunDist28Days = days28;
        _lastActivityDistUpdate = Time.now().value();
    }
}

// The goal and sensor readings behind the side bars
(:test)
class BarSourcesDataHelper extends DataHelper {
    function initialize() { DataHelper.initialize(); }
    function getStressData() as Number? { return 11; }
    function getBBData() as Number? { return 22; }
    function getStepGoalProgress() as Number? { return 33; }
    function getFloorGoalProgress() as Number? { return 44; }
    function getActMinGoalProgress() as Number? { return 55; }
    function getMoveBar() as Number? { return 66; }
    function getSleepScoreData() as Number? { return 77; }
}

(:test)
class FakeDeviceSettings {
    var alarmCount as Number = 0;
    var doNotDisturb as Boolean = false;
    var phoneConnected as Boolean = false;
    var notificationCount as Number = 0;

    static function make(alarms as Number, dnd as Boolean, phone as Boolean, notifications as Number) as System.DeviceSettings {
        var settings = new FakeDeviceSettings();
        settings.alarmCount = alarms;
        settings.doNotDisturb = dnd;
        settings.phoneConnected = phone;
        settings.notificationCount = notifications;
        return settings as Object as System.DeviceSettings;
    }
}

(:test)
function testBarSources(logger as Test.Logger) as Boolean {
    var helper = new BarSourcesDataHelper();
    for (var source = 1; source <= 7; source++) {
        if (helper.getBarData(source) != source * 11) { return false; }
    }
    return helper.getBarData(-2) == null && helper.getBarData(0) == null;
}

(:test)
function testStressColors(logger as Test.Logger) as Boolean {
    return getStressColor(0) == 0x00AAFF && getStressColor(25) == 0x00AAFF
        && getStressColor(26) == 0xFFAA00 && getStressColor(50) == 0xFFAA00
        && getStressColor(51) == 0xFF5500 && getStressColor(75) == 0xFF5500
        && getStressColor(76) == 0xAA0000 && getStressColor(100) == 0xAA0000;
}

// The battery bar is made of characters; its length depends on the font the screen uses
(:test)
function testBatteryBar(logger as Test.Logger) as Boolean {
    var cases = [ [454, 1, 24], [454, 0, 35], [260, 1, 35], [260, 0, 20] ]; // screen height, font size, length
    var helper = new DataHelper();
    var level = System.getSystemStats().battery;
    for (var i = 0; i < cases.size(); i++) {
        var bar = helper.getBattData(3, cases[i][0], cases[i][1]);
        var max = cases[i][2];
        var filled = 0;
        for (var c = 0; c < bar.length(); c++) {
            if (bar.substring(c, c + 1).equals("|")) { filled += 1; }
        }
        if (bar.length() != max || filled != Math.round(level / 100.0 * max).toNumber()) {
            logger.debug("screen " + cases[i][0] + " font " + cases[i][1] + ": " + bar);
            return false;
        }
    }
    return helper.getBattData(-1, 260, 0).length() == 20; // "auto" shows the bar too
}

(:test)
function testBatteryText(logger as Test.Logger) as Boolean {
    var helper = new DataHelper();
    var stats = System.getSystemStats();
    var percent = stats.battery < 100 ? stats.battery.format("%d") + "%" : stats.battery.format("%d");
    var days = stats.batteryInDays != null ? Math.round(stats.batteryInDays).toNumber().format("%0d") + "D" : "";
    var ok = helper.getBattData(1, 260, 0).equals(percent)
        && helper.getBattData(0, 260, 0).equals(days)
        && helper.getBattData(2, 260, 0).equals("");
    return ok && helper.lastLowBattery == (stats.battery <= 15);
}

(:test)
function testIconStates(logger as Test.Logger) as Boolean {
    var helper = new DataHelper();
    var quiet = FakeDeviceSettings.make(0, false, false, 0);
    var busy = FakeDeviceSettings.make(2, true, true, 3);
    // setting, icon when nothing is going on, icon when everything is
    var cases = [
        [1, "", "A"],  // alarm
        [2, "", "D"],  // do not disturb
        [3, "M", "L"], // phone: always
        [4, "M", ""],  // phone: only when gone
        [6, "", "H"],  // notifications
        [7, "", "H"],  // notifications with a count
        [9, "X", "W"], // phone connected
        [-2, "", ""]
    ];
    for (var i = 0; i < cases.size(); i++) {
        var setting = cases[i][0] as Number;
        if (!helper.getIconState(setting, quiet).equals(cases[i][1]) || !helper.getIconState(setting, busy).equals(cases[i][2])) {
            logger.debug("icon setting " + setting);
            return false;
        }
    }
    return helper.getIconColor(1) == null; // only the training status icon has its own color
}

(:test)
function testNotificationCountOnTheIcon(logger as Test.Logger) as Boolean {
    var helper = new DataHelper();
    return helper.getIconCountOverlay(7, FakeDeviceSettings.make(0, false, false, 0)).equals("")
        && helper.getIconCountOverlay(7, FakeDeviceSettings.make(0, false, false, 3)).equals("3")
        && helper.getIconCountOverlay(7, FakeDeviceSettings.make(0, false, false, 9)).equals("9")
        && helper.getIconCountOverlay(7, FakeDeviceSettings.make(0, false, false, 12)).equals("9+")
        && helper.getIconCountOverlay(6, FakeDeviceSettings.make(0, false, false, 3)).equals("");
}

(:test)
function testCgmTrendArrows(logger as Test.Logger) as Boolean {
    var helper = new ExposedDataHelper();
    return helper.trendArrow("R").equals("a") && helper.trendArrow("r").equals("b")
        && helper.trendArrow("n").equals("c") && helper.trendArrow("d").equals("d")
        && helper.trendArrow("D").equals("e") && helper.trendArrow("?").equals("");
}

// The VO2 max arrow compares with the oldest reading of the last 30 days
(:test)
function testVo2Trend(logger as Test.Logger) as Boolean {
    var today = Time.now().value() / 86400;
    var helper = new ExposedDataHelper();
    Application.Storage.deleteValue("vo2run_hist");
    var ok = helper.vo2Trend(50).equals(""); // the first reading: nothing to compare with

    Application.Storage.setValue("vo2run_hist", [ [today - 10, 48] ]);
    ok = ok && helper.vo2Trend(50).equals("b");
    var stored = Application.Storage.getValue("vo2run_hist") as Array;
    ok = ok && stored.size() == 2; // 10 days since the last entry, so today's is kept

    Application.Storage.setValue("vo2run_hist", [ [today - 10, 52] ]);
    ok = ok && helper.vo2Trend(50).equals("d");

    Application.Storage.setValue("vo2run_hist", [ [today - 6, 50] ]);
    ok = ok && helper.vo2Trend(50).equals("c");

    Application.Storage.setValue("vo2run_hist", [ [today - 40, 40], [today - 2, 55] ]);
    ok = ok && helper.vo2Trend(50).equals(""); // the old one is dropped, one is left
    stored = Application.Storage.getValue("vo2run_hist") as Array;
    ok = ok && stored.size() == 1;

    Application.Storage.deleteValue("vo2run_hist");
    return ok;
}

(:test)
function testDailyCounterStartsAgainEachDay(logger as Test.Logger) as Boolean {
    var now = Time.now();
    var today = Time.Gregorian.info(now, Time.FORMAT_SHORT);
    var yesterday = now.subtract(new Time.Duration(86400)) as Time.Moment;

    TestStorage.setCounter(5);
    var helper = new DataHelper();
    var ok = helper.getDailyCounterFormatted(today).equals("5");

    Application.Storage.setValue("dailyCounterDay", TestStorage.dayKey(yesterday));
    helper = new DataHelper();
    ok = ok && helper.getDailyCounterFormatted(today).equals("0")
        && Application.Storage.getValue("dailyCounter") == 0
        && Application.Storage.getValue("dailyCounterDay") == TestStorage.dayKey(now);
    TestStorage.clear();
    return ok;
}

// The distance fields built from the activity history, one per field type
(:test)
function testActivityDistanceFields(logger as Test.Logger) as Boolean {
    var helper = new ExposedDataHelper();
    helper.setActivityDistances(10000, 20000, 1000, 30000, 40000); // meters
    var expected = { 58 => "010.0", 59 => "020.0", 65 => "001.0", 66 => "030.0", 67 => "040.0" } as Dictionary;
    var types = expected.keys();
    for (var i = 0; i < types.size(); i++) {
        var value = helper.getRecentActivityDistFormatted(types[i] as Number, 0.001, 5);
        if (!value.equals(expected[types[i]])) {
            logger.debug("type " + types[i] + " gave " + value);
            return false;
        }
    }
    return true;
}

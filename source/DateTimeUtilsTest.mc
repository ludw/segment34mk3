import Toybox.Application;
import Toybox.Lang;
import Toybox.Test;
import Toybox.Time;

// Unit tests for dates, hours and timezones.
// Run with: monkeyc --unit-test -d fenix7

// A date as Gregorian.info would give it; day_of_week 1 is Sunday
(:test)
class FakeDate {
    var year as Number = 2026;
    var month as Number = 3;
    var day as Number = 5;
    var day_of_week as Number = 5;

    static function make() as Time.Gregorian.Info { return new FakeDate() as Object as Time.Gregorian.Info; }
}

// The same answer worked out another way: minutes after midnight UTC plus the offset
(:test)
class ZoneClock {
    static function at(offset as Number, width as Number, twelveHour as Boolean) as String {
        var utc = Time.Gregorian.utcInfo(Time.now(), Time.FORMAT_SHORT);
        var minutes = (utc.hour * 60 + utc.min + offset + 2880) % 1440;
        var hour = minutes / 60;
        var min = (minutes % 60).format("%02d");
        var shownHour = twelveHour ? (hour % 12 == 0 ? 12 : hour % 12) : hour;
        if (width < 5) { return shownHour.format("%02d") + min; }
        if (twelveHour) { return shownHour.format("%02d") + min + (hour >= 12 ? "P" : "A"); }
        return shownHour.format("%02d") + ":" + min;
    }
}

(:test)
function testFormatHour(logger as Test.Logger) as Boolean {
    // hour format setting: 0 = as the watch, 1 = 24 h, 2 = 12 h
    return formatHour(0, true, 0) == 0 && formatHour(13, true, 0) == 13
        && formatHour(0, false, 0) == 12 && formatHour(12, false, 0) == 12 && formatHour(13, false, 0) == 1
        && formatHour(13, false, 1) == 13 && formatHour(13, true, 2) == 1;
}

(:test)
function testLeapYears(logger as Test.Logger) as Boolean {
    return isLeapYear(2024) && isLeapYear(2000) && !isLeapYear(2023) && !isLeapYear(1900);
}

// Expected values from the ISO 8601 calendar, mostly around new year
(:test)
function testIsoWeekNumbers(logger as Test.Logger) as Boolean {
    var cases = [
        [2020, 12, 31, 53], [2021, 1, 1, 53], [2021, 1, 4, 1], [2023, 1, 1, 52], [2024, 1, 1, 1],
        [2024, 2, 29, 9], [2024, 12, 30, 1], [2025, 12, 29, 1], [2026, 1, 1, 1], [2026, 12, 24, 52],
        [2026, 12, 31, 53], [2027, 1, 1, 53], [2027, 1, 4, 1]
    ];
    for (var i = 0; i < cases.size(); i++) {
        var week = isoWeekNumber(cases[i][0], cases[i][1], cases[i][2], 0);
        if (week != cases[i][3]) {
            logger.debug(cases[i].toString() + " gave " + week);
            return false;
        }
    }
    return isoWeekNumber(2026, 12, 24, 1) == 53 && isoWeekNumber(2026, 12, 24, -1) == 51; // week offset setting
}

(:test)
function testAutomaticDateFormat(logger as Test.Logger) as Boolean {
    var date = dayName(5) + ", 5 " + monthName(3);
    return formatDate(0, "", 0, 0, FakeDate.make()).equals(date + " 2026")
        && formatDate(0, "", 1, 0, FakeDate.make()).equals(date); // large font: no room for the year
}

(:test)
function testCustomDateFormat(logger as Test.Logger) as Boolean {
    var shown = formatDate(1, "y-m-d o n w!", 0, 0, FakeDate.make());
    var expected = "2026-03-5 " + dayName(5) + " " + monthName(3) + " 10!";
    if (!shown.equals(expected)) { logger.debug(shown); }
    return shown.equals(expected);
}

// The names are kept from the last call, so they must follow when asked for another
(:test)
function testDayAndMonthNames(logger as Test.Logger) as Boolean {
    var sunday = dayName(1);
    var monday = dayName(2);
    var january = monthName(1);
    var december = monthName(12);
    return !sunday.equals(monday) && dayName(1).equals(sunday)
        && !january.equals(december) && monthName(1).equals(january)
        && sunday.equals(Application.loadResource(Rez.Strings.DAY_OF_WEEK_SUN))
        && december.equals(Application.loadResource(Rez.Strings.MONTH_DEC));
}

(:test)
function testSecondaryTimezoneOffsets(logger as Test.Logger) as Boolean {
    var offsets = [0, 60, -210, 330, 345, -720, 840, 1439, -1439]; // minutes from UTC
    var ok = true;
    for (var i = 0; i < offsets.size(); i++) {
        // width, watch is 24 h, hour format, timezone hour format, expect 12 h
        var cases = [ [5, true, 0, 0, false], [4, true, 0, 0, false], [5, false, 0, 0, true],
                      [4, true, 2, 0, true], [5, false, 0, 1, false], [5, true, 1, 2, true] ];
        for (var c = 0; c < cases.size(); c++) {
            var o = offsets[i];
            var width = cases[c][0] as Number;
            var before = ZoneClock.at(o, width, cases[c][4] as Boolean);
            var shown = secondaryTimezone(o, width, cases[c][1] as Boolean, cases[c][2] as Number, cases[c][3] as Number);
            if (!shown.equals(before) && !shown.equals(ZoneClock.at(o, width, cases[c][4] as Boolean))) {
                logger.debug("offset " + o + " case " + c + " gave " + shown + " not " + before);
                ok = false;
            }
        }
    }
    return ok;
}

// Military date-time group: DDHHMMZmmmYY in UTC
(:test)
function testDateTimeGroup(logger as Test.Logger) as Boolean {
    var before = Time.Gregorian.utcInfo(Time.now(), Time.FORMAT_SHORT);
    var shown = getDateTimeGroup();
    var after = Time.Gregorian.utcInfo(Time.now(), Time.FORMAT_SHORT);
    var suffix = "Z" + monthName(before.month) + before.year.toString().substring(2, 4);
    return shown.substring(6, shown.length()).equals(suffix)
        && (shown.substring(0, 6).equals(before.day.format("%02d") + before.hour.format("%02d") + before.min.format("%02d"))
            || shown.substring(0, 6).equals(after.day.format("%02d") + after.hour.format("%02d") + after.min.format("%02d")));
}

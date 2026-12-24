import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Test;
import Toybox.Time;

// What the watchface draws for a given set of settings. The view is drawn into a RecordingDc.
// Run with: monkeyc --unit-test -d fenix7 (and an AMOLED watch for the low power screen)

// Side bar values that a test can choose
(:test)
class FixedBarsDataHelper extends DataHelper {
    var left as Number?;
    var right as Number?;

    function initialize(leftValue as Number?, rightValue as Number?) {
        DataHelper.initialize();
        left = leftValue;
        right = rightValue;
    }

    // Source 1 (stress) is the default left bar and 2 (body battery) the default right one
    function getBarData(source as Number) as Number? {
        return source == 2 ? right : left;
    }
}

(:test)
class FixedIconsDataHelper extends DataHelper {
    function initialize() { DataHelper.initialize(); }
    function getIconState(setting as Number, devSettings as System.DeviceSettings) as String {
        return setting == 1 ? "A" : "D";
    }
    function getIconCountOverlay(setting as Number, devSettings as System.DeviceSettings) as String {
        return setting == 1 ? "7" : "";
    }
}

(:test)
class ViewExpect {
    // "14:05" as the clock should read at this moment, in the given style
    static function clock(separator as String, hourFormat as String, twelveHour as Boolean, amPm as Boolean) as String {
        var now = System.getClockTime();
        var hour = now.hour;
        if (twelveHour) { hour = (hour % 12 == 0) ? 12 : hour % 12; }
        var after = amPm ? (now.hour >= 12 ? "P" : "A") : "";
        return hour.format(hourFormat) + separator + now.min.format("%02d") + after;
    }

    // Renders and checks the clock, allowing for the minute changing in between
    static function drawsClock(view as TestView, separator as String, hourFormat as String, twelveHour as Boolean, amPm as Boolean) as Boolean {
        var before = clock(separator, hourFormat, twelveHour, amPm);
        var dc = view.render();
        return dc.drew(before) || dc.drew(clock(separator, hourFormat, twelveHour, amPm));
    }

    // The text of the clock in this render
    static function clockText(view as TestView) as String {
        return view.values()[:dataClock] as String;
    }
}

// --- Clock ---

(:test)
function testViewClock24Hour(logger as Test.Logger) as Boolean {
    var settings = new TestSettings({ "hourFormat" => 1, "timeSeparator" => 0 });
    var ok = ViewExpect.drawsClock(new TestView(), ":", "%02d", false, false);
    settings.restore();
    return ok;
}

(:test)
function testViewClock12HourShowsAmPm(logger as Test.Logger) as Boolean {
    var settings = new TestSettings({ "hourFormat" => 2 }); // separator "auto"
    var view = new TestView();
    var ok = ViewExpect.drawsClock(view, "", "%02d", true, true);
    ok = ok && view.render().drew("####B"); // the unlit segments have room for the A or P
    settings.restore();
    return ok;
}

(:test)
function testViewClockSeparators(logger as Test.Logger) as Boolean {
    var separators = [ [1, " "], [2, ""], [5, ";"] ];
    var settings = new TestSettings({ "hourFormat" => 1 });
    var ok = true;
    for (var i = 0; i < separators.size(); i++) {
        settings.set({ "timeSeparator" => separators[i][0] });
        ok = ok && ViewExpect.drawsClock(new TestView(), separators[i][1] as String, "%02d", false, false);
    }
    settings.restore();
    return ok;
}

(:test)
function testViewClockWithoutZeroPadding(logger as Test.Logger) as Boolean {
    var settings = new TestSettings({ "hourFormat" => 1, "timeSeparator" => 0, "zeropadHour" => false });
    var ok = ViewExpect.drawsClock(new TestView(), ":", "%2d", false, false);
    settings.restore();
    return ok;
}

(:test)
function testViewUnlitClockSegmentsCanBeTurnedOff(logger as Test.Logger) as Boolean {
    var settings = new TestSettings({ "showDataBg" => false, "timeSeparator" => 0 });
    var on = new TestView().render().drew("#####");
    settings.set({ "showClockBg" => false });
    var off = new TestView().render().drew("#####");
    settings.restore();
    return on && !off;
}

// Styles 2 and 3 add an outline on top of the filled digits and 5 draws only the outline,
// but only watches with an outline font (AMOLED) can.
(:test)
function testViewClockOutlineStyles(logger as Test.Logger) as Boolean {
    var settings = new TestSettings({ "hourFormat" => 1 });
    var ok = true;
    for (var style = 0; style <= 5; style++) {
        settings.set({ "clockOutlineStyle" => style });
        var view = new TestView();
        var dc = view.render();
        var expected = ((style == 2 || style == 3) && view.hasOutlineFont()) ? 2 : 1;
        if (dc.count(ViewExpect.clockText(view)) != expected) {
            logger.debug("outline style " + style + " drew the clock " + dc.count(ViewExpect.clockText(view)) + " times");
            ok = false;
        }
    }
    settings.restore();
    return ok;
}

(:test)
function testViewThemeColorsTheClock(logger as Test.Logger) as Boolean {
    var settings = new TestSettings({ "colorTheme" => 12, "hourFormat" => 1, "showClockBg" => false }); // white on black
    var view = new TestView();
    var dc = view.render();
    var white = dc.colorOf(ViewExpect.clockText(view)) == 0xFFFFFF;
    settings.set({ "colorTheme" => 13 }); // black on white
    view = new TestView();
    dc = view.render();
    var black = dc.colorOf(ViewExpect.clockText(view)) == 0x000000;
    settings.restore();
    return white && black;
}

// --- Fields and labels ---

(:test)
function testViewFieldsShowTheirSettings(logger as Test.Logger) as Boolean {
    TestStorage.setCounter(4321);
    var settings = new TestSettings({ "leftValueShows" => 68, "middleValueShows" => 37, "tzName2" => "abc",
                                      "rightValueShows" => -2, "bottomFieldShows" => -2 });
    var dc = new TestView().render();
    var ok = dc.drew("4321") && dc.drew("ABC:");
    settings.restore();
    TestStorage.clear();
    return ok;
}

(:test)
function testViewHiddenFieldDrawsNoValueOrLabel(logger as Test.Logger) as Boolean {
    var settings = new TestSettings({ "leftValueShows" => 37, "tzName2" => "abc" });
    var shown = new TestView().render().drew("ABC:");
    settings.set({ "leftValueShows" => -2 });
    var gone = new TestView().render().drew("ABC:");
    settings.restore();
    return shown && !gone;
}

// 0 = all labels, 1 = none, 2 = bottom row only, 3 = top row only
(:test)
function testViewLabelVisibility(logger as Test.Logger) as Boolean {
    var settings = new TestSettings({ "sunriseFieldShows" => 15, "tzName1" => "top",
                                      "leftValueShows" => 37, "tzName2" => "bottom" });
    var expected = [ [true, true], [false, false], [false, true], [true, false] ];
    var ok = true;
    for (var visibility = 0; visibility < 4; visibility++) {
        settings.set({ "labelVisibility" => visibility });
        var dc = new TestView().render();
        if (dc.drew("TOP:") != expected[visibility][0] || dc.drew("BOTTOM:") != expected[visibility][1]) {
            logger.debug("labelVisibility " + visibility);
            ok = false;
        }
    }
    settings.restore();
    return ok;
}

// The digits of the four bottom fields for each "Field layout" setting
(:test)
function testViewFieldLayouts(logger as Test.Logger) as Boolean {
    var layouts = [ [3,3,3,0], [3,4,3,0], [3,3,4,0], [4,3,3,0], [4,3,4,0], [3,4,4,0], [4,4,3,0], [4,4,4,0],
                    [3,3,3,3], [3,3,3,4], [4,3,3,3], [4,4,0,0], [5,3,3,0], [5,0,0,0], [5,5,0,0], [3,5,3,0] ];
    var settings = new TestSettings({});
    var ok = true;
    for (var layout = 1; layout <= 16; layout++) {
        settings.set({ "fieldLayout" => layout });
        var widths = new TestView().fieldWidths();
        for (var i = 0; i < 4; i++) {
            if (widths[i] != layouts[layout - 1][i]) {
                logger.debug("layout " + layout + " gave " + widths);
                ok = false;
            }
        }
    }
    settings.restore();
    return ok;
}

(:test)
function testViewFourFieldLayoutDrawsFourValues(logger as Test.Logger) as Boolean {
    TestStorage.setCounter(789);
    var settings = new TestSettings({ "fieldLayout" => 9, "leftValueShows" => 68, "middleValueShows" => 68,
                                      "rightValueShows" => 68, "fourthValueShows" => 68 });
    var four = new TestView().render().count("789");
    settings.set({ "fieldLayout" => 1 }); // three fields
    var three = new TestView().render().count("789");
    settings.restore();
    TestStorage.clear();
    return four == 4 && three == 3;
}

(:test)
function testViewValueAlignment(logger as Test.Logger) as Boolean {
    TestStorage.setCounter(789);
    var settings = new TestSettings({ "leftValueShows" => 68 });
    var justify = [ Graphics.TEXT_JUSTIFY_LEFT, Graphics.TEXT_JUSTIFY_CENTER, Graphics.TEXT_JUSTIFY_RIGHT ];
    var ok = true;
    for (var alignment = 0; alignment < 3; alignment++) {
        settings.set({ "bottomFieldAlignment" => alignment });
        var dc = new TestView().render();
        ok = ok && dc.justifyOf("789") == justify[alignment];
    }
    settings.restore();
    TestStorage.clear();
    return ok;
}

// The icons sit on either side of the bottom field, with a count on top where there is one
(:test)
function testViewIconsFlankTheBottomField(logger as Test.Logger) as Boolean {
    var settings = new TestSettings({});
    var view = new TestView();
    view.dataHelper = new FixedIconsDataHelper();
    var dc = view.render();
    var ok = dc.drew("7") && dc.drew("A") && dc.xOf("A") < view.centerPixel()
        && dc.xOf("D") > view.centerPixel();
    settings.restore();
    return ok;
}

(:test)
function testViewNotificationCountFollowsTheDateAlignment(logger as Test.Logger) as Boolean {
    TestStorage.setCounter(6);
    var settings = new TestSettings({ "notificationCountShows" => 68, "showSeconds" => false });
    var view = new TestView();
    var dc = view.render();
    var ok = dc.justifyOf("6") == Graphics.TEXT_JUSTIFY_RIGHT && dc.xOf("6") > view.centerPixel();

    settings.set({ "dateAlignment" => 1 }); // date centred, so the count moves to the left
    view = new TestView();
    dc = view.render();
    ok = ok && dc.justifyOf("6") == Graphics.TEXT_JUSTIFY_LEFT && dc.xOf("6") < view.centerPixel();
    settings.restore();
    TestStorage.clear();
    return ok;
}

(:test)
function testViewInfoMessageReplacesTheDateOnce(logger as Test.Logger) as Boolean {
    var settings = new TestSettings({});
    var view = new TestView();
    view.resolver.infoMessage = "HELLO";
    var first = view.render().drew("HELLO");
    view.forceDataRefresh();
    var second = view.render().drew("HELLO");
    settings.restore();
    return first && !second;
}

// --- Side bars ---

(:test)
function testViewSideBarsScaleWithTheValue(logger as Test.Logger) as Boolean {
    var settings = new TestSettings({});
    var view = new TestView();
    view.dataHelper = new FixedBarsDataHelper(50, 100);
    var bars = view.render().rects;
    var max = view.barLimitPixels();
    var ok = bars.size() == 2
        && bars[0][3] == Toybox.Math.round(max / 2.0).toNumber() && bars[1][3] == max
        && bars[0][2] == view.barWidthPixels() && bars[0][0] < view.centerPixel() && bars[1][0] > view.centerPixel()
        && bars[0][1] + bars[0][3] == bars[1][1] + bars[1][3]; // both stand on the same line
    settings.restore();
    return ok;
}

// A beaten goal makes the bar grow past the clock (on purpose), unless the height is limited.
(:test)
function testViewSideBarOverAHundredPercent(logger as Test.Logger) as Boolean {
    var settings = new TestSettings({});
    var view = new TestView();
    view.dataHelper = new FixedBarsDataHelper(150, null);
    var free = view.render();
    var ok = free.rects.size() == 1 && free.lines.size() == 0
        && free.rects[0][3] == Toybox.Math.round(view.barLimitPixels() * 1.5).toNumber();

    settings.set({ "limitBarHeight" => true });
    view = new TestView();
    view.dataHelper = new FixedBarsDataHelper(150, null);
    var limited = view.render();
    ok = ok && limited.rects[0][3] == view.barLimitPixels()
        && limited.lines.size() == 1 // the limit line, at the top of the bar
        && limited.lines[0][1] == limited.rects[0][1];
    settings.restore();
    return ok;
}

(:test)
function testViewMoveBarHasFourTicks(logger as Test.Logger) as Boolean {
    var settings = new TestSettings({ "leftBarShows" => 6 });
    var view = new TestView();
    view.dataHelper = new FixedBarsDataHelper(55, null);
    var dc = view.render();
    var ok = dc.rects.size() == 1 && dc.lines.size() == 4;
    settings.restore();
    return ok;
}

(:test)
function testViewNoBarWithoutData(logger as Test.Logger) as Boolean {
    var settings = new TestSettings({});
    var view = new TestView();
    view.dataHelper = new FixedBarsDataHelper(null, null);
    var ok = view.render().rects.size() == 0;
    settings.restore();
    return ok;
}

// --- Battery ---

(:test)
function testViewBatteryVariants(logger as Test.Logger) as Boolean {
    var settings = new TestSettings({ "batteryVariant" => 1 });
    var view = new TestView();
    var dc = view.render();
    var percent = view.values()[:dataBattery] as String;
    var ok = percent.find(System.getSystemStats().battery.format("%d")) == 0 && dc.drew(percent);

    settings.set({ "batteryVariant" => 3 }); // bar made of characters
    view = new TestView();
    dc = view.render();
    var bar = view.values()[:dataBattery] as String;
    ok = ok && bar.length() >= 20 && dc.drew(bar);

    settings.set({ "batteryVariant" => 2 }); // hidden
    view = new TestView();
    dc = view.render();
    ok = ok && !dc.drew(percent) && !dc.drew(bar) && !dc.drew("B") && !dc.drew("C") && !dc.drew("T");
    settings.restore();
    return ok;
}

// --- Updates, seconds and low power ---

(:test)
function testViewSecondsCanBeHidden(logger as Test.Logger) as Boolean {
    var settings = new TestSettings({});
    var view = new TestView();
    view.render();
    var shown = (view.values()[:dataSeconds] as String).length() == 2;
    settings.set({ "showSeconds" => false });
    view = new TestView();
    view.render();
    var gone = (view.values()[:dataSeconds] as String).length() == 0;
    settings.restore();
    return shown && gone;
}

(:test)
function testViewSecondsFieldCanShowData(logger as Test.Logger) as Boolean {
    TestStorage.setCounter(321);
    var settings = new TestSettings({ "secondsShows" => 68 });
    var ok = new TestView().render().drew("321");
    settings.restore();
    TestStorage.clear();
    return ok;
}

(:test)
function testViewValuesRefreshOnTheUpdateInterval(logger as Test.Logger) as Boolean {
    TestStorage.setCounter(4321);
    var settings = new TestSettings({ "leftValueShows" => 68, "updateFreq" => 60 });
    var view = new TestView();
    var first = view.render().drew("4321");
    view.dataHelper.dailyCounter = 8765;
    var cached = view.render().drew("4321"); // too soon for new values
    view.forceDataRefresh();
    var refreshed = view.render().drew("8765");
    settings.restore();
    TestStorage.clear();
    return first && cached && refreshed;
}

(:test)
function testViewSettingsChangeIsApplied(logger as Test.Logger) as Boolean {
    TestStorage.setCounter(4321);
    var settings = new TestSettings({ "leftValueShows" => 68 });
    var view = new TestView();
    var before = view.render().drew("4321");
    settings.set({ "leftValueShows" => -2 });
    view.onSettingsChanged();
    var after = view.render().drew("4321");
    settings.restore();
    TestStorage.clear();
    return before && !after;
}

(:test)
function testViewDrawsNothingWhileHidden(logger as Test.Logger) as Boolean {
    var settings = new TestSettings({});
    var view = new TestView();
    view.onHide();
    var dc = view.render();
    var gone = dc.texts.size() == 0 && dc.clears == 0;
    view.onShow();
    var shown = view.render().texts.size() > 0;
    settings.restore();
    return gone && shown;
}

// Without burn-in protection (MIP) the whole face stays, minus the seconds
(:test)
function testViewSleepingWatchWithoutBurnInDrawsTheWholeFace(logger as Test.Logger) as Boolean {
    TestStorage.setCounter(4321);
    var settings = new TestSettings({ "leftValueShows" => 68, "hourFormat" => 1, "timeSeparator" => 0 });
    var view = new TestView();
    view.setBurnInProtection(false);
    view.onEnterSleep();
    var dc = view.render();
    var ok = dc.drew("4321") && dc.drew(ViewExpect.clockText(view))
        && (view.values()[:dataSeconds] as String).length() == 0;
    view.onExitSleep();
    view.render();
    ok = ok && (view.values()[:dataSeconds] as String).length() == 2;
    settings.restore();
    TestStorage.clear();
    return ok;
}

// Once a second in low power only the seconds are redrawn, inside a clip
(:test)
function testViewPartialUpdateDrawsOnlyTheSeconds(logger as Test.Logger) as Boolean {
    var settings = new TestSettings({ "alwaysShowSeconds" => true });
    var view = new TestView();
    view.setBurnInProtection(false);
    view.onEnterSleep();
    view.render();
    var dc = view.renderPartial();
    var ok = dc.texts.size() == 1 && (dc.texts[0][3] as String).length() == 2 && dc.clip != null;
    var full = view.render();
    ok = ok && full.clip == null && full.clears == 1;
    settings.restore();
    return ok;
}

(:test)
function testViewPartialUpdateStaysAwayFromOtherContent(logger as Test.Logger) as Boolean {
    var cases = [
        [ { "alwaysShowSeconds" => false }, false ],
        [ { "alwaysShowSeconds" => true, "secondsShows" => 32 }, false ], // the field shows something else
        [ { "alwaysShowSeconds" => true }, true ] // burn-in protection
    ];
    var ok = true;
    for (var i = 0; i < cases.size(); i++) {
        var settings = new TestSettings(cases[i][0] as Dictionary);
        var view = new TestView();
        view.setBurnInProtection(cases[i][1] as Boolean);
        view.onEnterSleep();
        view.render();
        var dc = view.renderPartial();
        ok = ok && dc.texts.size() == 0 && dc.clip == null;
        settings.restore();
    }
    return ok;
}

// The AMOLED low power screen: only the clock and the two low power fields
(:test, :AMOLED)
function testViewAlwaysOnScreen(logger as Test.Logger) as Boolean {
    TestStorage.setCounter(99);
    var settings = new TestSettings({ "aodFieldShows" => 68, "leftValueShows" => 37, "tzName2" => "abc",
                                      "hourFormat" => 1, "timeSeparator" => 0 });
    var view = new TestView();
    view.setBurnInProtection(true);
    view.onEnterSleep();
    var dc = view.render();
    var ok = dc.drew(ViewExpect.clockText(view)) && dc.drew("99") && !dc.drew("ABC:")
        && dc.rects.size() == 0 && dc.bitmaps == 1; // the dimming pattern

    settings.set({ "aodStyle" => 0 }); // nothing at all
    view.onSettingsChanged();
    dc = view.render();
    ok = ok && dc.texts.size() == 0 && dc.clears == 1;

    settings.set({ "aodStyle" => 2 }); // the whole face, thinned out by a pattern
    view.onSettingsChanged();
    dc = view.render();
    ok = ok && dc.drew("ABC:");
    settings.restore();
    TestStorage.clear();
    return ok;
}

// --- Weather and graphs, fed from what a weather service stores ---

(:test)
function testViewShowsStoredWeather(logger as Test.Logger) as Boolean {
    TestStorage.clear();
    TestStorage.setWeather({ "temperature" => 7, "condition" => 1, "precipitationChance" => 20 }, null);
    var settings = new TestSettings({ "weatherProvider" => 1, "tempUnit" => 1, "weatherFormat1" => "t p" });
    var dc = new TestView().render();
    var ok = dc.drew("7C 20%") && dc.drew(Application.loadResource(Rez.Strings.WEATHER_1) as String);
    settings.restore();
    TestStorage.clear();
    return ok;
}

(:test)
function testViewShowsWeatherServiceError(logger as Test.Logger) as Boolean {
    TestStorage.clear();
    Application.Storage.setValue("wx_error", "OWM: INVALID API KEY");
    var settings = new TestSettings({ "weatherProvider" => 1 });
    var ok = new TestView().render().drew("OWM: INVALID API KEY");
    settings.restore();
    TestStorage.clear();
    return ok;
}

// The top part can be a graph instead of the two fields
(:test)
function testViewTopGraph(logger as Test.Logger) as Boolean {
    TestStorage.clear();
    TestStorage.setWeather(null, TestStorage.hourlyRain([ 20, 60, 100 ]));
    var settings = new TestSettings({ "weatherProvider" => 1, "topPartShows" => 2, "histogramData" => 11,
                                      "leftBarShows" => -2, "rightBarShows" => -2 });
    var bars = new TestView().render();
    var ok = bars.rects.size() == 3 && bars.rects[0][3] < bars.rects[1][3] && bars.rects[1][3] < bars.rects[2][3];

    settings.set({ "graphStyle" => 1 }); // line
    var line = new TestView().render();
    ok = ok && line.rects.size() == 0 && line.lines.size() == 2;
    settings.restore();
    TestStorage.clear();
    return ok;
}

// The bottom field can be a small graph too
(:test)
function testViewBottomGraph(logger as Test.Logger) as Boolean {
    TestStorage.clear();
    TestStorage.setWeather(null, TestStorage.hourlyRain([ 20, 60, 100, 40 ]));
    var settings = new TestSettings({ "weatherProvider" => 1, "bottomFieldShows" => 111,
                                      "leftBarShows" => -2, "rightBarShows" => -2 });
    var view = new TestView();
    var ok = view.render().rects.size() == 4;
    settings.restore();
    TestStorage.clear();
    return ok;
}

// --- The square watch (Venu X1) has room for two bottom fields ---

(:test, :Square)
function testViewSquareTwoBottomFields(logger as Test.Logger) as Boolean {
    TestStorage.setCounter(555);
    var settings = new TestSettings({ "bottomFieldShows" => 68, "bottomField2Shows" => 68 });
    var view = new TestView();
    var dc = view.render();
    var ok = dc.count("555") == 2;
    settings.restore();
    TestStorage.clear();
    return ok;
}

(:test, :Square)
function testViewSquareSecondBottomFieldAloneIsCentred(logger as Test.Logger) as Boolean {
    TestStorage.setCounter(555);
    var settings = new TestSettings({ "bottomFieldShows" => -2, "bottomField2Shows" => 68 });
    var view = new TestView();
    var second = view.render();
    settings.set({ "bottomFieldShows" => 68, "bottomField2Shows" => -2 });
    var first = new TestView().render();
    var ok = second.drew("555") && second.xOf("555") == first.xOf("555") && second.yOf("555") == first.yOf("555");
    settings.restore();
    TestStorage.clear();
    return ok;
}

// --- Every setting value draws without crashing ---

// Sets each of the given values in turn on every listed setting and draws the face, both
// awake and asleep. A crash is what would stop the watchface on a watch.
(:test)
class ViewSmoke {
    static function run(logger as Test.Logger, names as Array<String>, values as Array, extra as Dictionary) as Boolean {
        var settings = new TestSettings(extra);
        var view = new TestView();
        var ok = true;
        for (var i = 0; i < values.size(); i++) {
            var change = {} as Dictionary;
            for (var n = 0; n < names.size(); n++) { change[names[n]] = values[i]; }
            settings.set(change);
            view.onSettingsChanged();
            var awake = view.render().texts.size() > 0;
            view.onEnterSleep();
            view.render();
            view.renderPartial();
            view.onExitSleep();
            if (!awake) {
                logger.debug(names[0] + " = " + values[i] + " drew no text");
                ok = false;
            }
        }
        settings.restore();
        return ok;
    }

    static function fieldSettings() as Array<String> {
        return ["sunriseFieldShows", "sunsetFieldShows", "leftValueShows", "middleValueShows", "rightValueShows",
                "fourthValueShows", "bottomFieldShows", "weatherLine1Shows", "weatherLine2Shows", "dateFieldShows",
                "notificationCountShows", "secondsShows", "aodFieldShows", "aodRightFieldShows"];
    }
}

// The field types are split over several tests to stay clear of the simulator's time limit
(:test)
function testViewSmokeFieldTypesUpTo19(logger as Test.Logger) as Boolean {
    return ViewSmoke.run(logger, ViewSmoke.fieldSettings(),
        [-2, -1, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19], { "fieldLayout" => 9 });
}

(:test)
function testViewSmokeFieldTypesUpTo43(logger as Test.Logger) as Boolean {
    return ViewSmoke.run(logger, ViewSmoke.fieldSettings(),
        [20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43], {});
}

(:test)
function testViewSmokeFieldTypesFrom44(logger as Test.Logger) as Boolean {
    return ViewSmoke.run(logger, ViewSmoke.fieldSettings(),
        [44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 58, 59, 60, 61, 62, 63, 64, 65, 66, 67, 68,
         69, 72, 73, 74, 75, 76], { "fieldLayout" => 14 });
}

(:test)
function testViewSmokeGraphs(logger as Test.Logger) as Boolean {
    TestStorage.clear();
    TestStorage.setWeather(null, TestStorage.hourlyRain([ 0, 30, 70, 100 ]));
    var ok = true;
    for (var style = 0; style <= 2; style++) {
        ok = ViewSmoke.run(logger, ["histogramData"], [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12],
            { "topPartShows" => 2, "graphStyle" => style, "graphXAxisLabels" => style > 0,
              "graphYAxisLabels" => style > 0, "weatherProvider" => 1 }) && ok;
    }
    TestStorage.clear();
    return ok;
}

(:test)
function testViewSmokeBottomGraphs(logger as Test.Logger) as Boolean {
    TestStorage.clear();
    TestStorage.setWeather(null, TestStorage.hourlyRain([ 0, 30, 70, 100 ]));
    var ok = ViewSmoke.run(logger, ["bottomFieldShows"],
        [100, 101, 102, 103, 104, 105, 106, 107, 108, 109, 110, 111, 112], { "weatherProvider" => 1 });
    TestStorage.clear();
    return ok;
}

(:test)
function testViewSmokeThemes(logger as Test.Logger) as Boolean {
    return ViewSmoke.run(logger, ["colorTheme"],
        [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 30, 31], {});
}

(:test)
function testViewSmokeFontsAndLayouts(logger as Test.Logger) as Boolean {
    var ok = ViewSmoke.run(logger, ["clockFont"], [0, 1, 2, 3, 4], {});
    ok = ViewSmoke.run(logger, ["smallFontVariant", "bottomFontVariant"], [0, 1, 2], {}) && ok;
    ok = ViewSmoke.run(logger, ["fieldLayout"], [0, 1, 4, 9, 12, 13, 14, 15, 16], {}) && ok;
    ok = ViewSmoke.run(logger, ["fieldLayout"], [0, 1, 4, 9, 12, 14], { "fontSize" => 1 }) && ok;
    ok = ViewSmoke.run(logger, ["batteryVariant"], [-1, 0, 1, 2, 3], { "fontSize" => 1 }) && ok;
    return ViewSmoke.run(logger, ["bottomFieldShows"], [-2, 16], { "fontSize" => 1 }) && ok;
}

(:test)
function testViewSmokeAppearance(logger as Test.Logger) as Boolean {
    var ok = ViewSmoke.run(logger, ["clockGradientOverlay"], [0, 1, 2, 3, 4, 5], { "clockOutlineStyle" => 2 });
    ok = ViewSmoke.run(logger, ["aodStyle"], [0, 1, 2], { "clockOutlineStyle" => 4 }) && ok;
    ok = ViewSmoke.run(logger, ["topPartShows"], [0, 1, 2], {}) && ok;
    ok = ViewSmoke.run(logger, ["bottomFieldAlignment"], [0, 1, 2, 3], { "bottomFieldLabelAlignment" => 1 }) && ok;
    ok = ViewSmoke.run(logger, ["sideBarWidth"], [0, 1], { "limitBarHeight" => true }) && ok;
    ok = ViewSmoke.run(logger, ["aodAlignment", "dateAlignment", "hemisphere", "dateFormat"], [0, 1], {}) && ok;
    ok = ViewSmoke.run(logger, ["icon1", "icon2"], [-2, 1, 2, 3, 4, 5, 6, 7, 8, 9], {}) && ok;
    return ViewSmoke.run(logger, ["leftBarShows", "rightBarShows"], [-2, 1, 2, 3, 4, 5, 6, 7],
        { "stressDynamicColor" => true }) && ok;
}

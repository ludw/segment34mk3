import Toybox.Test;
import Toybox.Lang;
import Toybox.Time;
import Toybox.Application;
import Toybox.Graphics;
import Toybox.WatchUi;

// Unit tests for GraphRenderer static helpers (mini graph field codes).
// Run with: monkeyc --unit-test -d fenix7

(:test)
function testIsGraphCodeTrue(logger as Test.Logger) as Boolean {
    return GraphRenderer.isGraphCode(100)
        && GraphRenderer.isGraphCode(112)
        && GraphRenderer.isGraphCode(105);
}

(:test)
function testIsGraphCodeFalse(logger as Test.Logger) as Boolean {
    return !GraphRenderer.isGraphCode(99)
        && !GraphRenderer.isGraphCode(113)
        && !GraphRenderer.isGraphCode(16)
        && !GraphRenderer.isGraphCode(-2);
}

(:test)
function testGraphCodeToDataSource(logger as Test.Logger) as Boolean {
    return GraphRenderer.graphCodeToDataSource(100) == 0
        && GraphRenderer.graphCodeToDataSource(112) == 12
        && GraphRenderer.graphCodeToDataSource(105) == 5
        && GraphRenderer.graphCodeToDataSource(108) == 8;
}

(:test)
function testHistoryWindowPressureIsSixHours(logger as Test.Logger) as Boolean {
    return GraphRenderer.historyWindowSecs(4) == 21600;
}

(:test)
function testPressureBoundsSteadyUsesSixHpaWindow(logger as Test.Logger) as Boolean {
    var bounds = GraphRenderer.pressureBoundsHpa(100780.0f, 100840.0f);
    return bounds[0] == 1005.0f && bounds[1] == 1011.0f;
}

(:test)
function testPressureBoundsModerateFrontTrend(logger as Test.Logger) as Boolean {
    var bounds = GraphRenderer.pressureBoundsHpa(100610.0f, 101020.0f);
    return bounds[0] == 1005.0f && bounds[1] == 1011.0f;
}

(:test)
function testPressureBoundsLargeStormChangeExpands(logger as Test.Logger) as Boolean {
    var bounds = GraphRenderer.pressureBoundsHpa(100400.0f, 101400.0f);
    return bounds[0] == 1003.0f && bounds[1] == 1015.0f;
}

(:test)
function testPressureYAxisLabelShowsFullHpaNot1K(logger as Test.Logger) as Boolean {
    var gr = new GraphRenderer();
    gr.configure(2, 2, 40, 60, 2, null, 8, 4, 0, false, true, 0, true, true, 0);
    return gr.formatYAxisLabel(1011.0f).equals("1011")
        && gr.formatYAxisLabel(1005.0f).equals("1005");
}

(:test)
function testTemperatureYAxisLabelFollowsTemperatureUnit(logger as Test.Logger) as Boolean {
    var gr = new GraphRenderer();
    gr.configure(2, 2, 40, 60, 2, null, 8, 6, 0, false, true, 0, true, true, 0);
    var celsius = gr.formatYAxisLabel(21.0f);
    gr.tempUnit = "F";
    return celsius.equals("21") && gr.formatYAxisLabel(21.0f).equals("70");
}

// Rounding the base to the nearest metre could put it above the lowest reading, which then vanished.
(:test)
function testElevationBaseIsNeverAboveTheLowestReading(logger as Test.Logger) as Boolean {
    var lows = [ -430.0f, -20.3f, -1.4f, -1.3f, -0.3f, 0.0f, 0.6f, 2.6f, 812.0f ];
    for (var i = 0; i < lows.size(); i++) {
        if (GraphRenderer.elevationBase(lows[i]) > lows[i]) {
            logger.debug("base above " + lows[i]);
            return false;
        }
    }
    return true;
}

// Uses the simulator's temperature history, which varies over the two hours.
(:test)
function testTemperatureBarsStartAtTheColdestReading(logger as Test.Logger) as Boolean {
    var gr = new GraphRenderer();
    gr.configure(2, 2, 1000, 60, 2, null, 8, 6, 0, false, true, 0, true, true, 0); // a slot per sample
    var bars = gr.getDataArrayByType(6);
    var lowest = 100;
    var highest = 0;
    for (var i = 0; i < bars.size(); i++) {
        if (bars[i] < 0) { continue; }
        if (bars[i] < lowest) { lowest = bars[i]; }
        if (bars[i] > highest) { highest = bars[i]; }
    }
    // The coldest bar is one degree tall, on the scale that the warmest one fills.
    var oneDegree = Toybox.Math.round(100.0 / (gr.cachedGraphYMax - gr.cachedGraphYMin + 1)).toNumber();
    return highest == 100 && lowest >= oneDegree - 1 && lowest <= oneDegree + 1;
}

(:test)
function testHistoryWindowOthersAreTwoHours(logger as Test.Logger) as Boolean {
    return GraphRenderer.historyWindowSecs(0) == 7200
        && GraphRenderer.historyWindowSecs(2) == 7200
        && GraphRenderer.historyWindowSecs(5) == 7200;
}

(:test)
function testFormatGraphAxisValueNegativeSingleDigit(logger as Test.Logger) as Boolean {
    return formatGraphAxisValue(-3.5f).equals("-3.5")
        && formatGraphAxisValue(-0.5f).equals("-0.5")
        && formatGraphAxisValue(-15.0f).equals("-15")
        && formatGraphAxisValue(-1500.0f).equals("-1K");
}

(:test)
function testGoalPercentReturnsNumber(logger as Test.Logger) as Boolean {
    var pct = goalPercent(50, 100);
    return (pct instanceof Lang.Number) && pct == 50;
}

(:test)
function testSecondaryTimezoneDoesNotCrash(logger as Test.Logger) as Boolean {
    var tz24 = secondaryTimezone(-210, 4, true, 0, 1);
    var tz12 = secondaryTimezone(-210, 5, false, 0, 2);
    return tz24.length() == 4 && tz12.length() == 5;
}

(:test)
function testParseThemeStringMalformedDoesNotCrash(logger as Test.Logger) as Boolean {
    var tm = new ThemeManager();
    tm.update(0, 30, -1, 0, "#", "", null);
    if (tm.colors.size() != 13) { return false; }
    tm.resetNightMode();
    tm.update(0, 30, -1, 0, "#ZZZZZZ,#000000,#000000,#000000,#000000,#000000,#000000,#000000,#000000,#000000,#000000,#000000,#000000", "", null);
    return tm.colors.size() == 13 && tm.infoMessage.equals("THEME ERROR");
}

(:test)
function testPrecipAmountZeroReturnsNumberArray(logger as Test.Logger) as Boolean {
    var now = Time.now().value();
    Toybox.Application.Storage.setValue("hourly_forecast", [
        { "forecastTime" => now + 600, "precipitationAmount" => 0.0f },
        { "forecastTime" => now + 4200 }
    ]);
    var gr = new GraphRenderer();
    var arr = gr.getDataArrayByType(12);
    Toybox.Application.Storage.deleteValue("hourly_forecast");
    return arr.size() == 2 && (arr[0] instanceof Lang.Number) && (arr[1] instanceof Lang.Number);
}

// --- Graph data ---

(:test)
class GraphFixture {
    static function renderer(dataSource as Number, style as Number, xLabels as Boolean, yLabels as Boolean,
                             is24h as Boolean) as GraphRenderer {
        var graph = new GraphRenderer();
        graph.configure(2, 2, 40, 60, 2, Application.loadResource(Rez.Fonts.smol) as WatchUi.FontResource, 8,
                        dataSource, style, xLabels, yLabels, 0, is24h, true, 0);
        return graph;
    }

    // Draws 50 px high at (100, 10)
    static function draw(graph as GraphRenderer, data as Array<Number>, data2 as Array<Number>?) as RecordingDc {
        var themes = new ThemeManager();
        themes.update(-1, 12, -1, 0, "", "", null);
        var dc = new RecordingDc();
        graph.drawGraph(dc as Object as Graphics.Dc, data, data2, 100, 10, 50, themes.colors);
        return dc;
    }

    static function heights(dc as RecordingDc) as String {
        var heights = "";
        for (var i = 0; i < dc.rects.size(); i++) { heights += dc.rects[i][3] + " "; }
        return heights;
    }

    static function timeOfDay(secondsFromNow as Number, is24h as Boolean) as String {
        var info = Time.Gregorian.info(Time.now().add(new Time.Duration(secondsFromNow)), Time.FORMAT_SHORT);
        if (is24h) { return info.hour.format("%02d") + ":" + info.min.format("%02d"); }
        var hour = info.hour % 12 == 0 ? 12 : info.hour % 12;
        return hour + ":" + info.min.format("%02d") + (info.hour >= 12 ? "P" : "A");
    }
}

// Chance of rain for the current hour and the seven after it
(:test)
function testRainChanceArray(logger as Test.Logger) as Boolean {
    var now = Time.now().value();
    var chances = [];
    var hours = [-2, -0.5, 1, 7.9, 8.1];
    for (var i = 0; i < hours.size(); i++) {
        chances.add({ "forecastTime" => now + (hours[i] * 3600).toNumber(), "precipitationChance" => 10 * (i + 1) });
    }
    chances.add({ "forecastTime" => now + 7200 }); // no chance given
    chances.add({ "precipitationChance" => 99 });  // no time given
    TestStorage.setWeather(null, chances);
    var graph = new GraphRenderer();
    var data = graph.getDataArrayByType(11);
    var ok = data.toString().equals([20, 30, 40, 0].toString()) && graph.cachedGraphYMax == 100.0;
    TestStorage.clear();
    ok = ok && graph.getDataArrayByType(11).size() == 0 && graph.getDataArrayByType(12).size() == 0;
    return ok;
}

// Amounts are scaled to the largest, which becomes the top of the axis
(:test)
function testRainAmountArray(logger as Test.Logger) as Boolean {
    var now = Time.now().value();
    var hourly = [];
    var amounts = [0.5f, 2.0f, 1.0f, null];
    for (var i = 0; i < amounts.size(); i++) {
        hourly.add({ "forecastTime" => now + 600 + i * 3600, "precipitationAmount" => amounts[i] });
    }
    TestStorage.setWeather(null, hourly);
    var graph = new GraphRenderer();
    var data = graph.getDataArrayByType(12);
    var ok = data.toString().equals([25, 100, 50, 0].toString()) && graph.cachedGraphYMax == 2.0f;
    TestStorage.clear();
    return ok;
}

// Every history source gives one value per column (-1 where there is none), or nothing at all
(:test)
function testSensorHistoryArrays(logger as Test.Logger) as Boolean {
    var graph = GraphFixture.renderer(0, 0, false, false, true);
    var withData = 0;
    for (var source = 0; source <= 7; source++) {
        var data = graph.getDataArrayByType(source);
        if (data.size() == 0) { continue; }
        withData += 1;
        if (data.size() != 40) { return false; }
        for (var i = 0; i < data.size(); i++) {
            if (data[i] < -1 || (data[i] > 100 && source != 2)) {
                logger.debug("source " + source + " gave " + data[i]);
                return false;
            }
        }
    }
    return withData > 0;
}

(:test)
function testDailyActivityArrays(logger as Test.Logger) as Boolean {
    var graph = new GraphRenderer();
    for (var source = 8; source <= 10; source++) {
        var data = graph.getDataArrayByType(source);
        var highest = 0;
        for (var i = 0; i < data.size(); i++) {
            if (data[i] < 0 || data[i] > 100) { return false; }
            if (data[i] > highest) { highest = data[i]; }
        }
        // Today and up to six days before, scaled to the best of them
        if (data.size() > 7 || (data.size() > 0 && highest != 100)) { return false; }
        if (source == 10 && data.size() > 0 && graph.cachedGraphData2.size() != data.size()) { return false; }
    }
    return true;
}

// The data is read once a minute, or when the source changes
(:test)
function testGraphDataCache(logger as Test.Logger) as Boolean {
    TestStorage.clear();
    TestStorage.setWeather(null, TestStorage.hourlyRain([10, 20]));
    var graph = new GraphRenderer();
    var first = graph.getCachedDataArray(11, 1).toString();
    TestStorage.setWeather(null, TestStorage.hourlyRain([30, 40]));
    var ok = graph.getCachedDataArray(11, 1).toString().equals(first)
        && !graph.getCachedDataArray(11, 2).toString().equals(first);
    TestStorage.setWeather(null, TestStorage.hourlyRain([50]));
    ok = ok && graph.getCachedDataArray(11, 2).size() == 2;
    graph.clearCache();
    ok = ok && graph.getCachedDataArray(11, 2).size() == 1;
    TestStorage.clear();
    return ok;
}

// --- Graph drawing ---

(:test)
function testBarGraph(logger as Test.Logger) as Boolean {
    var dc = GraphFixture.draw(GraphFixture.renderer(0, 0, false, false, true), [100, 50, -1, 10], null);
    // Full height, half, a gap, a tenth; standing on the bottom of a graph centred on x = 100
    var ok = GraphFixture.heights(dc).equals("50 25 5 ") && dc.lines.size() == 0
        && dc.rects[0][0] == 92 && dc.rects[1][0] == 96 && dc.rects[2][0] == 104 // the gap keeps its place
        && dc.rects[0][1] == 10 && dc.rects[1][1] == 35;
    if (!ok) { logger.debug(dc.rects.toString()); }
    return ok;
}

(:test)
function testStressBarsAreColoredByLevel(logger as Test.Logger) as Boolean {
    var dc = GraphFixture.draw(GraphFixture.renderer(7, 0, false, false, true), [20, 40, 60, 80], null);
    for (var i = 0; i < 4; i++) {
        if (dc.rects[i][4] != getStressColor(20 + 20 * i)) { return false; }
    }
    return dc.rects.size() == 4;
}

(:test)
function testDailyBarGraph(logger as Test.Logger) as Boolean {
    // A day with nothing still gets a 1 px stub, and the step goal is a line across
    var graph = GraphFixture.renderer(9, 0, false, false, true);
    graph.graphGoalLine = 50;
    var dc = GraphFixture.draw(graph, [100, 0], null);
    var ok = GraphFixture.heights(dc).equals("50 1 ") && dc.lines.size() == 1 && dc.lines[0][1] == 35;
    // Active minutes: the vigorous part is stacked under the moderate one, never taller than the whole
    dc = GraphFixture.draw(GraphFixture.renderer(10, 0, false, false, true), [100, 60], [40, 80]);
    return ok && GraphFixture.heights(dc).equals("30 20 30 ") && dc.rects[0][1] == 10 && dc.rects[1][1] == 40;
}

(:test)
function testLineGraph(logger as Test.Logger) as Boolean {
    var data = [0, 50, -1, 100, 100];
    var dc = GraphFixture.draw(GraphFixture.renderer(0, 1, false, false, true), data, null);
    // Two segments, broken at the gap, spread over the full width
    var ok = dc.lines.size() == 2 && dc.rects.size() == 0
        && dc.lines[0][0] == 40 && dc.lines[1][2] == 160 && dc.lines[0][1] == 59 && dc.lines[1][3] == 10;
    dc = GraphFixture.draw(GraphFixture.renderer(0, 2, false, false, true), data, null);
    return ok && dc.lines.size() == 2 && dc.rects.size() == 4; // style 2 adds a dot per reading
}

(:test)
function testGraphWithoutDataDrawsNothing(logger as Test.Logger) as Boolean {
    var dc = GraphFixture.draw(GraphFixture.renderer(0, 0, true, true, true), [], null);
    return dc.rects.size() == 0 && dc.lines.size() == 0 && dc.texts.size() == 0;
}

(:test)
function testGraphAxisLabels(logger as Test.Logger) as Boolean {
    var graph = GraphFixture.renderer(0, 0, true, true, true); // body battery: 0 to 100, two hours
    graph.getDataArrayByType(0);
    var start = GraphFixture.timeOfDay(-7200, true);
    var end = GraphFixture.timeOfDay(0, true);
    var dc = GraphFixture.draw(graph, [10, 20], null);
    return dc.lines.size() == 2 && dc.drew("100") && dc.drew("0.0")
        && (dc.drew(start) || dc.drew(GraphFixture.timeOfDay(-7200, true)))
        && (dc.drew(end) || dc.drew(GraphFixture.timeOfDay(0, true)));
}

// The time labels follow the data: history ends now, forecasts start now, days are named
(:test)
function testGraphTimeLabels(logger as Test.Logger) as Boolean {
    var forecast = GraphFixture.renderer(11, 0, true, false, false);
    var left = GraphFixture.timeOfDay(0, false);
    var right = GraphFixture.timeOfDay(8 * 3600, false);
    var ok = (forecast.getGraphXLabel(true).equals(left) || forecast.getGraphXLabel(true).equals(GraphFixture.timeOfDay(0, false)))
        && (forecast.getGraphXLabel(false).equals(right) || forecast.getGraphXLabel(false).equals(GraphFixture.timeOfDay(8 * 3600, false)));

    var pressure = GraphFixture.renderer(4, 0, true, false, true);
    var sixAgo = GraphFixture.timeOfDay(-21600, true);
    ok = ok && (pressure.getGraphXLabel(true).equals(sixAgo) || pressure.getGraphXLabel(true).equals(GraphFixture.timeOfDay(-21600, true)));

    var daily = GraphFixture.renderer(9, 0, true, false, true);
    var today = Time.Gregorian.info(Time.now(), Time.FORMAT_SHORT).day_of_week as Number;
    var sixDaysAgo = (today - 1 + 1) % 7 + 1; // the weekday six days back is tomorrow's
    return ok && daily.getGraphXLabel(false).equals(dayName(today)) && daily.getGraphXLabel(true).equals(dayName(sixDaysAgo));
}

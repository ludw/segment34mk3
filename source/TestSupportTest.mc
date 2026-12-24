import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Position;
import Toybox.System;
import Toybox.Time;
import Toybox.WatchUi;

// Shared helpers for the unit tests. Everything here must be (:test), which keeps it out of
// release builds.

// A Dc that records what is drawn. Calls also go to a real Dc (of a tiny bitmap), so that a
// missing font or a wrong argument type still fails.
(:test)
class RecordingDc {
    var texts as Array = [];  // [x, y, font, text, justify, color]
    var rects as Array = [];  // [x, y, width, height, color]
    var lines as Array = [];  // [x1, y1, x2, y2, color]
    var bitmaps as Number = 0;
    var clears as Number = 0;
    var clip as Array? = null;

    hidden var _bitmap;
    hidden var _dc;
    hidden var _color = 0;

    function initialize() {
        var size = { :width => 16, :height => 16 };
        _bitmap = (Graphics has :createBufferedBitmap)
            ? Graphics.createBufferedBitmap(size).get()
            : new Graphics.BufferedBitmap(size);
        _dc = _bitmap.getDc();
    }

    function setColor(foreground, background) as Void { _color = foreground; _dc.setColor(foreground, background); }
    function setPenWidth(width) as Void { _dc.setPenWidth(width); }
    function setClip(x, y, width, height) as Void { clip = [x, y, width, height]; _dc.setClip(x, y, width, height); }
    function clearClip() as Void { clip = null; _dc.clearClip(); }
    function clear() as Void { clears += 1; _dc.clear(); }
    function getTextWidthInPixels(text, font) as Number { return _dc.getTextWidthInPixels(text, font); }

    function drawText(x, y, font, text, justify) as Void {
        _dc.drawText(x, y, font, text, justify);
        texts.add([x, y, font, text, justify, _color]);
    }

    function fillRectangle(x, y, width, height) as Void {
        _dc.fillRectangle(x, y, width, height);
        rects.add([x, y, width, height, _color]);
    }

    function drawLine(x1, y1, x2, y2) as Void {
        _dc.drawLine(x1, y1, x2, y2);
        lines.add([x1, y1, x2, y2, _color]);
    }

    function drawBitmap(x, y, bitmap) as Void {
        _dc.drawBitmap(x, y, bitmap);
        bitmaps += 1;
    }

    // The first text drawn that equals the given string, or null
    function find(text as String) as Array? {
        for (var i = 0; i < texts.size(); i++) {
            var drawn = texts[i][3];
            if (drawn != null && drawn.equals(text)) { return texts[i]; }
        }
        return null;
    }

    function drew(text as String) as Boolean { return find(text) != null; }

    // Where and how a text was first drawn; -1 if it was not. These keep the tests free of
    // chains on untyped array elements, which the type checker can take forever over.
    function xOf(text as String) as Number { return column(text, 0); }
    function yOf(text as String) as Number { return column(text, 1); }
    function justifyOf(text as String) as Number { return column(text, 4); }
    function colorOf(text as String) as Number { return column(text, 5); }

    hidden function column(text as String, index as Number) as Number {
        var drawn = find(text);
        if (drawn == null) { return -1; }
        return drawn[index] as Number;
    }

    function count(text as String) as Number {
        var found = 0;
        for (var i = 0; i < texts.size(); i++) {
            var drawn = texts[i][3];
            if (drawn != null && drawn.equals(text)) { found += 1; }
        }
        return found;
    }
}

// The settings for one test. Every setting starts at its default, so that a test does not
// depend on what is saved in the simulator, and the given values are applied on top.
// Call restore() when done; a test that crashed before that is cleaned up by the next one.
(:test)
class TestSettings {
    hidden var _saved as Dictionary = {}; // the values to put back

    function initialize(values as Dictionary) {
        set(defaults());
        set(values);
    }

    // A copy of resources/settings/properties.xml
    hidden function defaults() as Dictionary {
        return {
            "colorTheme" => 8, "nightColorTheme" => -1, "nightThemeActivation" => 0,
            "colorOverride" => "", "colorOverride2" => "", "hourFormat" => 0,
            "zeropadHour" => true, "timeSeparator" => 4, "tempUnit" => 0, "distanceUnit" => 0,
            "showTempUnit" => true, "windUnit" => 0, "precipAmountUnit" => 0, "pressureUnit" => 0,
            "notificationCountShows" => 32, "secondsShows" => -3, "showSeconds" => true,
            "topPartShows" => 0, "sunriseFieldShows" => 35, "sunsetFieldShows" => 36,
            "histogramData" => 0, "histogramSize" => 0, "graphStyle" => 0,
            "graphXAxisLabels" => false, "graphYAxisLabels" => false, "clockOutlineStyle" => 0,
            "clockGradientOverlay" => 0, "clockFont" => 0, "fontSize" => 0, "showClockBg" => true,
            "showDataBg" => true, "alwaysShowSeconds" => false, "updateFreq" => 5,
            "batteryVariant" => -1, "weatherLine1Shows" => 60, "weatherLine2Shows" => 61,
            "weatherFormat1" => "t w p", "weatherFormat2" => "c", "fieldLayout" => 0,
            "leftValueShows" => 5, "middleValueShows" => 9, "rightValueShows" => 0,
            "fourthValueShows" => -2, "bottomFieldShows" => 16, "bottomField2Shows" => -2,
            "bottomGraphStyle" => 0, "aodStyle" => 1, "aodFieldShows" => -1,
            "aodRightFieldShows" => -2, "dateFieldShows" => -1, "leftBarShows" => 1,
            "rightBarShows" => 2, "sideBarWidth" => 0, "limitBarHeight" => false,
            "aodAlignment" => 0, "dateAlignment" => 0, "bottomFieldAlignment" => 2,
            "bottomFieldLabelAlignment" => 0, "dateFormat" => 0, "dateCustomFormat" => "o, d n",
            "smallFontVariant" => 2, "bottomFontVariant" => 2, "hemisphere" => 0, "tzOffset1" => 0,
            "tzOffset2" => 0, "tzName1" => "UTC TIME", "tzName2" => "TZ2", "tzHourFormat" => 0,
            "icon1" => 1, "icon2" => 2, "weekOffset" => 0, "pressToOpenTop" => 0,
            "pressToOpenMiddle" => 0, "pressToOpenBottomLeft" => 0, "pressToOpenBottomCenter" => 0,
            "pressToOpenBottomRight" => 0, "labelVisibility" => 0, "stressDynamicColor" => false,
            "weatherProvider" => 0, "owmApiKey" => "", "owmLocationOverride" => "",
            "owmRefreshInterval" => 7200, "uvIndexClearSky" => true
        } as Dictionary;
    }

    function set(values as Dictionary) as Void {
        var keys = values.keys();
        for (var i = 0; i < keys.size(); i++) {
            var key = keys[i] as String;
            if (!_saved.hasKey(key)) { _saved[key] = Application.Properties.getValue(key); }
            Application.Properties.setValue(key, values[key] as Application.PropertyValueType);
        }
    }

    function restore() as Void {
        var keys = _saved.keys();
        for (var i = 0; i < keys.size(); i++) {
            var key = keys[i] as String;
            Application.Properties.setValue(key, _saved[key] as Application.PropertyValueType);
        }
        _saved = {};
    }
}

(:test)
class TestPlaces {
    // Weather observed somewhere in the watch's own timezone. There today's sunrise and sunset
    // are both today, so tests give the same result at any time of day, wherever they are run.
    static function here() as StoredWeather {
        var longitude = System.getClockTime().timeZoneOffset / 240.0; // 15 degrees an hour
        if (longitude > 180) { longitude -= 360; }
        var weather = new StoredWeather();
        weather.observationLocationPosition = new Position.Location(
            { :latitude => 45.0, :longitude => longitude, :format => :degrees });
        return weather;
    }
}

(:test)
class TestStorage {
    // Removes everything the watchface keeps between runs
    static function clear() as Void {
        var keys = ["current_conditions", "hourly_forecast", "rain_forecast", "wx_error", "wx_last_update",
                    "owm_forecast_high", "owm_forecast_low", "dailyCounter", "dailyCounterDay",
                    "vo2run_hist", "vo2bike_hist"];
        for (var i = 0; i < keys.size(); i++) { Application.Storage.deleteValue(keys[i]); }
    }

    static function dayKey(moment as Time.Moment) as Number {
        var day = Time.Gregorian.info(moment, Time.FORMAT_SHORT);
        return day.year * 10000 + (day.month as Number) * 100 + day.day;
    }

    // The daily counter is a field value that a test can set
    static function setCounter(value as Number) as Void {
        Application.Storage.setValue("dailyCounterDay", dayKey(Time.now()));
        Application.Storage.setValue("dailyCounter", value);
    }

    // Weather as a background service would leave it (weatherProvider 1 or 2 reads this)
    static function setWeather(current as Dictionary?, hourly as Array?) as Void {
        if (current != null) {
            if (!current.hasKey("timestamp")) { current["timestamp"] = Time.now().value() - 60; }
            Application.Storage.setValue("current_conditions", current as Application.PropertyValueType);
        }
        if (hourly != null) { Application.Storage.setValue("hourly_forecast", hourly as Application.PropertyValueType); }
    }

    // An hourly forecast starting within the next hour, with the given chances of rain
    static function hourlyRain(chances as Array<Number>) as Array {
        var now = Time.now().value();
        var hourly = [];
        for (var i = 0; i < chances.size(); i++) {
            hourly.add({ "forecastTime" => now + 600 + 3600 * i, "precipitationChance" => chances[i] });
        }
        return hourly;
    }
}

// The watchface view, with a way to draw it and to look inside.
(:test)
class TestView extends Segment34View {
    function initialize() { Segment34View.initialize(); }

    function render() as RecordingDc {
        var dc = new RecordingDc();
        onUpdate(dc as Object as Graphics.Dc);
        return dc;
    }

    function renderPartial() as RecordingDc {
        var dc = new RecordingDc();
        onPartialUpdate(dc as Object as Graphics.Dc);
        return dc;
    }

    function values() as Dictionary { return cachedValues; }
    function setBurnInProtection(on as Boolean) as Void { canBurnIn = on; }
    function fieldWidths() as Array<Number> { return getFieldWidths(); }
    function hasOutlineFont() as Boolean { return fontClockOutline != null; }
    function barWidthPixels() as Number { return actualBarWidth; }
    function barLimitPixels() as Number { return maxSideBarHeight; }
    function centerPixel() as Number { return centerX; }
}

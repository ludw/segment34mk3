import Toybox.Application;
import Toybox.System;
import Toybox.Test;
import Toybox.Time;
import Toybox.Lang;

// Unit tests for WeatherDisplayHelper.maxUvIndexNext8h()
// Max UV index over the next 8 hours from the hourly forecast stored in
// Application.Storage. Window matches the precip graph convention:
//   keep entries where -3600 <= (forecastTime - now) < 8*3600
// Run with: monkeyc --unit-test -d fenix7

// Helper: build an hourly-forecast entry dictionary like the ones stored by
// WeatherStorage / OpenMeteoService.
function makeUvEntry(forecastTime as Number, uvIndex as Float) as Dictionary {
    return {
        "forecastTime" => forecastTime,
        "uvIndex" => uvIndex
    };
}

(:test)
function testMaxUvNext8hEmpty(logger as Test.Logger) as Boolean {
    return WeatherDisplayHelper.maxUvIndexNext8h([], 1000) == null;
}

(:test)
function testMaxUvNext8hNullArray(logger as Test.Logger) as Boolean {
    return WeatherDisplayHelper.maxUvIndexNext8h(null, 1000) == null;
}

(:test)
function testMaxUvNext8hPicksMax(logger as Test.Logger) as Boolean {
    var now = 100000;
    var hf = [
        makeUvEntry(now, 2.0),
        makeUvEntry(now + 3600, 5.0),
        makeUvEntry(now + 7200, 3.0)
    ];
    return WeatherDisplayHelper.maxUvIndexNext8h(hf, now) == 5.0;
}

(:test)
function testMaxUvNext8hIgnoresOutsideWindow(logger as Test.Logger) as Boolean {
    var now = 100000;
    var hf = [
        makeUvEntry(now, 1.0),
        makeUvEntry(now + 7 * 3600, 7.0),        // within 8h window
        makeUvEntry(now + 10 * 3600, 9.0),       // beyond 8h -> ignore
        makeUvEntry(now - 2 * 3600, 8.0)         // older than 1h -> ignore
    ];
    return WeatherDisplayHelper.maxUvIndexNext8h(hf, now) == 7.0;
}

(:test)
function testMaxUvNext8hSkipsNullUv(logger as Test.Logger) as Boolean {
    var now = 100000;
    var hf = [
        makeUvEntry(now, 1.0),
        { "forecastTime" => now + 3600 },        // no uvIndex
        makeUvEntry(now + 7200, 4.0)
    ];
    return WeatherDisplayHelper.maxUvIndexNext8h(hf, now) == 4.0;
}

(:test)
function testMaxUvNext8hAllNull(logger as Test.Logger) as Boolean {
    var now = 100000;
    var hf = [
        { "forecastTime" => now },
        { "forecastTime" => now + 3600 }
    ];
    return WeatherDisplayHelper.maxUvIndexNext8h(hf, now) == null;
}

// --- Tests for WeatherDisplayHelper.formatRainForecast ---

(:test)
function testFormatRainForecastNullAndStale(logger as Test.Logger) as Boolean {
    var now = 100000;
    if (!WeatherDisplayHelper.formatRainForecast(null, now).equals("")) { return false; }
    if (!WeatherDisplayHelper.formatRainForecast([], now).equals("")) { return false; }
    // Stale: at <= now
    if (!WeatherDisplayHelper.formatRainForecast([0, now, 60], now).equals("")) { return false; }
    if (!WeatherDisplayHelper.formatRainForecast([1, now - 60, 0], now).equals("")) { return false; }
    return true;
}

(:test)
function testFormatRainForecastKind0And1Boundaries(logger as Test.Logger) as Boolean {
    var now = 100000;
    // < 60 min -> Xm
    if (!WeatherDisplayHelper.formatRainForecast([0, now + 30 * 60, 100], now).equals("100% IN 30M")) { return false; }
    if (!WeatherDisplayHelper.formatRainForecast([1, now + 59 * 60, 0], now).equals("DRY IN 59M")) { return false; }
    // 60 min -> 1h
    if (!WeatherDisplayHelper.formatRainForecast([0, now + 60 * 60, 60], now).equals("60% IN 1H")) { return false; }
    // 23h -> 23h
    if (!WeatherDisplayHelper.formatRainForecast([1, now + 23 * 3600, 0], now).equals("DRY IN 23H")) { return false; }
    // 24h -> 1d
    if (!WeatherDisplayHelper.formatRainForecast([0, now + 24 * 3600, 75], now).equals("75% IN 1D")) { return false; }
    // 2.5 days -> floor to 2d
    if (!WeatherDisplayHelper.formatRainForecast([0, now + 60 * 3600, 60], now).equals("60% IN 2D")) { return false; }
    return true;
}

(:test)
function testFormatRainForecastKind2And3(logger as Test.Logger) as Boolean {
    var now = 100000;
    // 3 days lookahead
    if (!WeatherDisplayHelper.formatRainForecast([2, now + 3 * 86400, 0], now).equals("DRY 3D+")) { return false; }
    if (!WeatherDisplayHelper.formatRainForecast([3, now + 3 * 86400 + 3600, 0], now).equals("RAIN 3D+")) { return false; }
    // 2 days lookahead
    if (!WeatherDisplayHelper.formatRainForecast([2, now + 2 * 86400, 0], now).equals("DRY 2D+")) { return false; }
    // < 1d remaining -> ""
    if (!WeatherDisplayHelper.formatRainForecast([2, now + 23 * 3600, 0], now).equals("")) { return false; }
    if (!WeatherDisplayHelper.formatRainForecast([3, now + 3600, 0], now).equals("")) { return false; }
    return true;
}

// --- UV index is rounded, not cut off ---

(:test)
function testUvIndexIsRounded(logger as Test.Logger) as Boolean {
    var w = new StoredWeather();
    w.uvIndex = 5.9f;
    Toybox.Application.Storage.setValue("hourly_forecast", [ makeUvEntry(Toybox.Time.now().value(), 6.7f) ]);
    var helper = new WeatherDisplayHelper();
    helper.update(w, null, "C", false, 0, 0, true, 0);
    var ok = helper.getUVIndex().equals("6") && helper.getMaxUvIndexNext8h().equals("7");
    Toybox.Application.Storage.deleteValue("hourly_forecast");
    return ok;
}

// --- Weather values as shown ---

(:test)
class DisplayFixture {
    static function weather() as StoredWeather {
        var w = new StoredWeather();
        w.temperature = -3;
        w.feelsLikeTemperature = -8.0f;
        w.highTemperature = 2;
        w.lowTemperature = -10;
        w.condition = 4;
        w.windBearing = 0;
        w.windSpeed = 10.0f;
        w.windGust = 15.0f;
        w.precipitationChance = 100;
        w.precipitationAmount = 2.0f;
        w.relativeHumidity = 75;
        w.uvIndex = 0.4f;
        w.cityName = "are";
        w.observationTimestamp = Time.now().value();
        return w;
    }

    static function helper(w as StoredWeather?, error as String?, unit as String, showUnit as Boolean,
                           windUnit as Number, precipUnit as Number) as WeatherDisplayHelper {
        var helper = new WeatherDisplayHelper();
        helper.update(w, error, unit, showUnit, windUnit, precipUnit, true, 0);
        return helper;
    }

    static function check(logger as Test.Logger, helper as WeatherDisplayHelper, format as String, expected as String) as Boolean {
        var shown = helper.getWeatherByFormat(format);
        if (shown.equals(expected)) { return true; }
        logger.debug(format + " gave " + shown + ", expected " + expected);
        return false;
    }
}

(:test)
function testWeatherFormatInCelsius(logger as Test.Logger) as Boolean {
    var helper = DisplayFixture.helper(DisplayFixture.weather(), null, "C", true, 0, 1);
    // A north wind (bearing 0) is drawn as the arrow pointing south
    return DisplayFixture.check(logger, helper, "t|f|l|w|g|p|r|h|u|n",
        "-3C|-8C|2C/-10C|e10|15|100%|2.0|75%|0|ARE");
}

(:test)
function testWeatherFormatInFahrenheitAndOtherUnits(logger as Test.Logger) as Boolean {
    var helper = DisplayFixture.helper(DisplayFixture.weather(), null, "F", false, 1, 2); // km/h, inches
    return DisplayFixture.check(logger, helper, "t f l w g r", "27 18 36/14 e36 54 0.08");
}

(:test)
function testWeatherConditionTexts(logger as Test.Logger) as Boolean {
    var w = DisplayFixture.weather();
    var ok = DisplayFixture.check(logger, DisplayFixture.helper(w, null, "C", true, 0, 0), "c|s",
        Application.loadResource(Rez.Strings.WEATHER_4) + "|SNOW");
    w.condition = 99; // a condition this version does not know
    ok = DisplayFixture.check(logger, DisplayFixture.helper(w, null, "C", true, 0, 0), "c|s",
        Application.loadResource(Rez.Strings.WEATHER_53) + "|UNKNOWN") && ok;
    // A service error takes the place of the condition
    return DisplayFixture.check(logger, DisplayFixture.helper(w, "OM: ERROR 400", "C", true, 0, 0), "c|s",
        "OM: ERROR 400|OM: ERROR 400") && ok;
}

(:test)
function testWeatherFormatKeepsOtherCharacters(logger as Test.Logger) as Boolean {
    var helper = DisplayFixture.helper(DisplayFixture.weather(), null, "C", true, 0, 0);
    return DisplayFixture.check(logger, helper, "H:t, (p)!", "H:-3C, (100%)!");
}

(:test)
function testWithoutWeatherNothingIsShown(logger as Test.Logger) as Boolean {
    var ok = DisplayFixture.check(logger, DisplayFixture.helper(null, null, "C", true, 0, 0), "tfwgprhulcsno", "");
    ok = DisplayFixture.check(logger, DisplayFixture.helper(new StoredWeather(), null, "C", true, 0, 0),
        "tfwgprhulcsno", "") && ok;
    var helper = DisplayFixture.helper(null, null, "C", true, 0, 0);
    var now = Time.now();
    return ok && helper.getHighTempFormatted().equals("") && helper.getLowTempFormatted().equals("")
        && helper.getSunriseOrSunsetFormatted(35, 5, now).equals("")
        && helper.getCivilTwilightFormatted(63, 5).equals("") && helper.getGoldenHourFormatted(72, 5).equals("")
        && helper.getNextSunEventFormatted(5).equals("") && helper.getNextCivilTwilightEventFormatted(5).equals("");
}

(:test)
function testWeatherLinesAreKeptUntilTheNextUpdate(logger as Test.Logger) as Boolean {
    var w = DisplayFixture.weather();
    var helper = DisplayFixture.helper(w, null, "C", true, 0, 0);
    var first = helper.getWeatherLine(true, "t");
    var second = helper.getWeatherLine(false, "h");
    w.temperature = 20;
    var ok = first.equals("-3C") && second.equals("75%") && helper.getWeatherLine(true, "t").equals("-3C");
    helper.update(w, null, "C", true, 0, 0, true, 0);
    return ok && helper.getWeatherLine(true, "t").equals("20C");
}

(:test)
function testFullChanceOfRainFitsThreeDigits(logger as Test.Logger) as Boolean {
    var helper = DisplayFixture.helper(DisplayFixture.weather(), null, "C", true, 0, 0);
    return helper.getPrecipFormatted(3).equals("100") && helper.getPrecipFormatted(4).equals("100%");
}

// Temperature unit: the setting wins over the watch
(:test)
function testTemperatureUnitSetting(logger as Test.Logger) as Boolean {
    var helper = new WeatherDisplayHelper();
    var watch = System.getDeviceSettings().temperatureUnits == System.UNIT_METRIC ? "C" : "F";
    return helper.getTempUnit(0).equals(watch) && helper.getTempUnit(1).equals("C") && helper.getTempUnit(2).equals("F");
}

// The sun fields for somewhere with a morning and an evening, in the order they happen
(:test)
function testSunFieldsAreInOrder(logger as Test.Logger) as Boolean {
    var helper = DisplayFixture.helper(TestPlaces.here(), null, "C", true, 0, 0);
    var times = [
        helper.getCivilTwilightFormatted(63, 4),                       // dawn
        helper.getSunriseOrSunsetFormatted(35, 4, Time.now()),         // sunrise
        helper.getGoldenHourFormatted(72, 4),                          // morning golden hour ends
        helper.getGoldenHourFormatted(73, 4),                          // evening golden hour starts
        helper.getSunriseOrSunsetFormatted(36, 4, Time.now()),         // sunset
        helper.getCivilTwilightFormatted(64, 4)                        // dusk
    ];
    for (var i = 0; i < times.size(); i++) {
        if (times[i].length() != 4) { return false; }
        if (i > 0 && times[i].toNumber() <= times[i - 1].toNumber()) {
            logger.debug(times.toString());
            return false;
        }
    }
    return helper.getNextSunEventFormatted(5).length() == 5 && helper.getNextCivilTwilightEventFormatted(4).length() == 4;
}

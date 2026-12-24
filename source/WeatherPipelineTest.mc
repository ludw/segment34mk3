import Toybox.Application;
import Toybox.Background;
import Toybox.Lang;
import Toybox.Test;
import Toybox.Time;
import Toybox.Weather;

// From a weather provider's response, through storage, to the text on the watch.
// Run with: monkeyc --unit-test -d fenix7

(:test)
class WeatherFixture {
    // What the face would show for the stored weather, in metric units
    static function shown(format as String) as String {
        var helper = new WeatherDisplayHelper();
        helper.update(new WeatherStorage().read(), null, "C", true, 0, 1, true, 0); // wind in m/s
        return helper.getWeatherByFormat(format);
    }

    static function done() as Void {
        TestStorage.clear();
        Background.deleteTemporalEvent();
    }

    static function openWeatherMapNow() as Dictionary {
        return {
            "main" => { "temp" => 6.6f, "feels_like" => 3.4f, "humidity" => 81 },
            "wind" => { "speed" => 5.0f, "deg" => 90, "gust" => 10.0f },
            "rain" => { "1h" => 0.5f },
            "snow" => { "1h" => 0.25f },
            "weather" => [ { "id" => 500 } ],
            "name" => "Umea",
            "dt" => Time.now().value() - 120
        } as Dictionary;
    }

    static function openWeatherMapForecast() as Dictionary {
        var now = Time.now().value();
        var list = [];
        for (var i = 0; i < 10; i++) {
            list.add({
                "dt" => now + 3600 + 10800 * i,
                "main" => { "temp" => 7.0f + i, "temp_max" => 8.0f + i, "temp_min" => 2.0f - i },
                "weather" => [ { "id" => 800 } ],
                "wind" => { "speed" => 4.0f, "deg" => 180 },
                "pop" => 0.35f,
                "rain" => { "3h" => 1.5f }
            });
        }
        return { "list" => list } as Dictionary;
    }

    static function openMeteo() as Dictionary {
        var now = Time.now().value();
        return {
            "current" => {
                "time" => now - 120, "temperature_2m" => 6.6f, "apparent_temperature" => 3.4f,
                "relative_humidity_2m" => 81, "wind_speed_10m" => 5.0f, "wind_direction_10m" => 90.0f,
                "wind_gusts_10m" => 10.0f, "precipitation" => 0.75f, "weather_code" => 61
            },
            "hourly" => {
                "time" => [ now + 600, now + 4200 ],
                "temperature_2m" => [ 7.0f, 8.0f ],
                "precipitation_probability" => [ 35, 70 ],
                "precipitation" => [ 0.0f, 1.5f ],
                "weather_code" => [ 3, 95 ],
                "wind_speed_10m" => [ 4.0f, 6.0f ],
                "wind_direction_10m" => [ 180.0f, 270.0f ],
                "wind_gusts_10m" => [ 9.0f, 12.0f ],
                "uv_index" => [ 2.2f, 3.3f ],
                "uv_index_clear_sky" => [ 4.4f, 5.5f ]
            },
            "daily" => { "temperature_2m_max" => [ 9.4f ], "temperature_2m_min" => [ -1.6f ] }
        } as Dictionary;
    }
}

(:test)
function testOpenWeatherMapCurrentWeather(logger as Test.Logger) as Boolean {
    TestStorage.clear();
    Application.Storage.setValue("wx_error", "OWM: INVALID API KEY");
    var service = new OpenWeatherService();
    service.onCurrentResponse(200, WeatherFixture.openWeatherMapNow());

    // temperature, feels like, humidity, wind (from the east, so blowing west), gust, amount, city, condition
    var expected = "7C|3C|81%|g5|10|0.8|UMEA|" + Application.loadResource(Rez.Strings.WEATHER_14);
    var shown = WeatherFixture.shown("t|f|h|w|g|r|n|c");
    var ok = shown.equals(expected)
        && Application.Storage.getValue("wx_error") == null // a good answer clears the error
        && Application.Storage.getValue("wx_last_update") != null;
    if (!ok) { logger.debug(shown); }
    WeatherFixture.done();
    return ok;
}

(:test)
function testOpenWeatherMapForecast(logger as Test.Logger) as Boolean {
    TestStorage.clear();
    var service = new OpenWeatherService();
    service.onCurrentResponse(200, WeatherFixture.openWeatherMapNow());
    service.onForecastResponse(200, WeatherFixture.openWeatherMapForecast());

    var hourly = Application.Storage.getValue("hourly_forecast") as Array;
    var first = hourly[0] as Dictionary;
    var ok = hourly.size() == 8 // a day of three-hour steps
        && first["condition"] == 0 && first["precipitationChance"] == 35 && first["precipitationAmount"] == 1.5f;
    // High and low of the next 24 hours, patched into the current weather
    var shown = WeatherFixture.shown("l p");
    ok = ok && shown.equals("15C/-5C 35%");
    if (!ok) { logger.debug(shown); }
    WeatherFixture.done();
    return ok;
}

(:test)
function testOpenWeatherMapErrors(logger as Test.Logger) as Boolean {
    TestStorage.clear();
    var service = new OpenWeatherService();
    service.onCurrentResponse(200, WeatherFixture.openWeatherMapNow());

    service.onCurrentResponse(500, null); // server trouble: keep what we have, say nothing
    service.onForecastResponse(500, null);
    service.onCurrentResponse(-104, null); // no phone connection
    var ok = Application.Storage.getValue("wx_error") == null && WeatherFixture.shown("t").equals("7C");

    service.onCurrentResponse(401, null);
    ok = ok && Application.Storage.getValue("wx_error").equals("OWM: INVALID API KEY")
        && WeatherFixture.shown("t").equals("7C");
    WeatherFixture.done();
    return ok;
}

(:test)
function testOpenMeteoResponse(logger as Test.Logger) as Boolean {
    TestStorage.clear();
    Application.Storage.setValue("wx_error", "OM: ERROR 429");
    var settings = new TestSettings({ "uvIndexClearSky" => false });
    new OpenMeteoService().onResponse(200, WeatherFixture.openMeteo());

    var expected = "7C|3C|81%|g5|10|0.8|9C/-2C|35%|2|" + Application.loadResource(Rez.Strings.WEATHER_14);
    var shown = WeatherFixture.shown("t|f|h|w|g|r|l|p|u|c");
    var hourly = Application.Storage.getValue("hourly_forecast") as Array;
    var second = hourly[1] as Dictionary;
    var ok = shown.equals(expected) && hourly.size() == 2
        && second["condition"] == 6 && second["windBearing"] == 270 && second["uvIndex"] == 3.3f
        && Application.Storage.getValue("wx_error") == null;
    if (!ok) { logger.debug(shown); }
    settings.restore();
    WeatherFixture.done();
    return ok;
}

(:test)
function testOpenMeteoClearSkyUv(logger as Test.Logger) as Boolean {
    TestStorage.clear();
    var settings = new TestSettings({ "uvIndexClearSky" => true });
    new OpenMeteoService().onResponse(200, WeatherFixture.openMeteo());
    var ok = WeatherFixture.shown("u").equals("4");
    settings.restore();
    WeatherFixture.done();
    return ok;
}

(:test)
function testOpenMeteoErrors(logger as Test.Logger) as Boolean {
    TestStorage.clear();
    var service = new OpenMeteoService();
    service.onResponse(503, null);
    var ok = Application.Storage.getValue("wx_error") == null
        && Application.Storage.getValue("current_conditions") == null;
    service.onResponse(429, null);
    ok = ok && Application.Storage.getValue("wx_error").equals("OM: ERROR 429");
    WeatherFixture.done();
    return ok;
}

// The "x" weather format asks for the next change between dry and rain
(:test)
function testRainForecastReachesTheScreen(logger as Test.Logger) as Boolean {
    TestStorage.clear();
    var settings = new TestSettings({ "weatherFormat1" => "x", "uvIndexClearSky" => false });
    new OpenMeteoService().onResponse(200, WeatherFixture.openMeteo()); // 35% now, 70% in 70 minutes
    var rain = Application.Storage.getValue("rain_forecast") as Array;
    var ok = rain[0] == 0 && rain[2] == 70 && WeatherFixture.shown("x").equals("70% IN 1H");
    settings.restore();
    WeatherFixture.done();
    return ok;
}

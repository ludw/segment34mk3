import Toybox.Application;
import Toybox.Background;
import Toybox.Test;
import Toybox.Lang;
import Toybox.Weather;

// Unit tests for OpenWeatherService.owmCodeToGarmin()
// OWM weather code → Garmin condition enum mapping.
// Run with: monkeyc --unit-test -d fenix7

(:test)
function testOwmCodeClear(logger as Test.Logger) as Boolean {
    return OpenWeatherService.owmCodeToGarmin(800) == 0;
}

(:test)
function testOwmCodeThunderstorm(logger as Test.Logger) as Boolean {
    return OpenWeatherService.owmCodeToGarmin(200) == 6;
}

(:test)
function testOwmCodeRain(logger as Test.Logger) as Boolean {
    return OpenWeatherService.owmCodeToGarmin(500) == 14
        && OpenWeatherService.owmCodeToGarmin(501) == 3
        && OpenWeatherService.owmCodeToGarmin(502) == 15;
}

(:test)
function testOwmCodeSnow(logger as Test.Logger) as Boolean {
    return OpenWeatherService.owmCodeToGarmin(600) == 16
        && OpenWeatherService.owmCodeToGarmin(601) == 4
        && OpenWeatherService.owmCodeToGarmin(602) == 17;
}

(:test)
function testOwmCodeFog(logger as Test.Logger) as Boolean {
    return OpenWeatherService.owmCodeToGarmin(701) == 8
        && OpenWeatherService.owmCodeToGarmin(741) == 8;
}

(:test)
function testOwmCodeClouds(logger as Test.Logger) as Boolean {
    return OpenWeatherService.owmCodeToGarmin(801) == 1
        && OpenWeatherService.owmCodeToGarmin(803) == 2
        && OpenWeatherService.owmCodeToGarmin(804) == 20;
}

(:test)
function testOwmCodeUnknown(logger as Test.Logger) as Boolean {
    return OpenWeatherService.owmCodeToGarmin(999) == 53;
}

(:test)
function testOwmCodeFreezingRainAndSleet(logger as Test.Logger) as Boolean {
    return OpenWeatherService.owmCodeToGarmin(511) == Weather.CONDITION_FREEZING_RAIN
        && OpenWeatherService.owmCodeToGarmin(611) == Weather.CONDITION_SLEET
        && OpenWeatherService.owmCodeToGarmin(612) == Weather.CONDITION_SLEET
        && OpenWeatherService.owmCodeToGarmin(613) == Weather.CONDITION_SLEET;
}

(:test)
function testOwmCodeSmokeSquallTornado(logger as Test.Logger) as Boolean {
    return OpenWeatherService.owmCodeToGarmin(711) == Weather.CONDITION_SMOKE
        && OpenWeatherService.owmCodeToGarmin(771) == Weather.CONDITION_SQUALL
        && OpenWeatherService.owmCodeToGarmin(781) == Weather.CONDITION_TORNADO;
}

(:test)
function testOwmCodeSnowShowersAreSnow(logger as Test.Logger) as Boolean {
    return OpenWeatherService.owmCodeToGarmin(620) == Weather.CONDITION_LIGHT_SNOW
        && OpenWeatherService.owmCodeToGarmin(621) == Weather.CONDITION_SNOW
        && OpenWeatherService.owmCodeToGarmin(622) == Weather.CONDITION_HEAVY_SNOW;
}

(:test)
function testOwmTemperaturesAreRounded(logger as Test.Logger) as Boolean {
    new OpenWeatherService().onCurrentResponse(200, { "main" => { "temp" => 21.9f } });
    new OpenWeatherService().onForecastResponse(200, { "list" => [
        { "main" => { "temp" => -0.6f, "temp_max" => 23.6f, "temp_min" => -0.6f } }
    ] });
    var cc = Application.Storage.getValue("current_conditions") as Dictionary;
    var hf = Application.Storage.getValue("hourly_forecast") as Array;
    var ok = cc["temperature"] == 22 && cc["highTemperature"] == 24 && cc["lowTemperature"] == -1
        && (hf[0] as Dictionary)["temperature"] == -1;
    var keys = [ "current_conditions", "hourly_forecast", "owm_forecast_high", "owm_forecast_low", "wx_last_update" ];
    for (var i = 0; i < keys.size(); i++) { Application.Storage.deleteValue(keys[i]); }
    Background.deleteTemporalEvent();
    return ok;
}

(:test)
function testOwmRainChanceIsRounded(logger as Test.Logger) as Boolean {
    // As Floats, 0.53 and 0.59 times 100 come out just under 53 and 59
    var format = Application.Properties.getValue("weatherFormat1") as String;
    Application.Properties.setValue("weatherFormat1", "x"); // so that "rain in X hours" is worked out too
    new OpenWeatherService().onForecastResponse(200, { "list" => [
        { "dt" => 1000, "pop" => 0.0f },
        { "dt" => 2000, "pop" => 0.53f },
        { "dt" => 3000, "pop" => 0.59f }
    ] });
    Application.Properties.setValue("weatherFormat1", format);
    var hf = Application.Storage.getValue("hourly_forecast") as Array;
    var rain = Application.Storage.getValue("rain_forecast") as Array;
    var ok = (hf[1] as Dictionary)["precipitationChance"] == 53
        && (hf[2] as Dictionary)["precipitationChance"] == 59
        && rain[2] == 53; // the chance when the rain starts
    var keys = [ "hourly_forecast", "rain_forecast", "wx_last_update" ];
    for (var i = 0; i < keys.size(); i++) { Application.Storage.deleteValue(keys[i]); }
    Background.deleteTemporalEvent();
    return ok;
}

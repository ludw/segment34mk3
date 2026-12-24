import Toybox.Application;
import Toybox.Background;
import Toybox.Lang;
import Toybox.Test;
import Toybox.Weather;

// Unit tests for OpenMeteoService: WMO weather code → Garmin condition, and temperatures.
// Run with: monkeyc --unit-test -d fenix7

(:test)
function testWmoCodeFreezingRain(logger as Test.Logger) as Boolean {
    return OpenMeteoService.wmoCodeToGarmin(56) == Weather.CONDITION_FREEZING_RAIN
        && OpenMeteoService.wmoCodeToGarmin(57) == Weather.CONDITION_FREEZING_RAIN
        && OpenMeteoService.wmoCodeToGarmin(66) == Weather.CONDITION_FREEZING_RAIN
        && OpenMeteoService.wmoCodeToGarmin(67) == Weather.CONDITION_FREEZING_RAIN;
}

(:test)
function testWmoCodeSnowShowersAreSnow(logger as Test.Logger) as Boolean {
    return OpenMeteoService.wmoCodeToGarmin(85) == Weather.CONDITION_LIGHT_SNOW
        && OpenMeteoService.wmoCodeToGarmin(86) == Weather.CONDITION_HEAVY_SNOW;
}

(:test)
function testOpenMeteoTemperaturesAreRounded(logger as Test.Logger) as Boolean {
    new OpenMeteoService().onResponse(200, {
        "current" => { "temperature_2m" => 21.9f },
        "hourly" => { "time" => [ 1000 ], "temperature_2m" => [ -0.6f ] },
        "daily" => { "temperature_2m_max" => [ 23.6f ], "temperature_2m_min" => [ -0.6f ] }
    });
    var cc = Application.Storage.getValue("current_conditions") as Dictionary;
    var hf = Application.Storage.getValue("hourly_forecast") as Array;
    var ok = cc["temperature"] == 22 && cc["highTemperature"] == 24 && cc["lowTemperature"] == -1
        && (hf[0] as Dictionary)["temperature"] == -1;
    var keys = [ "current_conditions", "hourly_forecast", "wx_last_update" ];
    for (var i = 0; i < keys.size(); i++) { Application.Storage.deleteValue(keys[i]); }
    Background.deleteTemporalEvent();
    return ok;
}

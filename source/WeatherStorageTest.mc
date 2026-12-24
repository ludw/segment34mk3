import Toybox.Application;
import Toybox.Lang;
import Toybox.Test;
import Toybox.Time;
import Toybox.Weather;

// Unit tests for how WeatherStorage.read() picks hourly forecast entries.
// The forecast is stored oldest first by every weather provider.
// Run with: monkeyc --unit-test -d fenix7

(:test)
function testReadFillsGapsFromNearestFutureSlot(logger as Test.Logger) as Boolean {
    var now = Time.now().value();
    Application.Storage.setValue("current_conditions", { "timestamp" => now - 60, "temperature" => 5 });
    Application.Storage.setValue("hourly_forecast", [
        { "forecastTime" => now - 3600, "windGust" => 3.0f, "precipitationAmount" => 0.3f },
        { "forecastTime" => now + 100,  "windGust" => 7.0f, "precipitationAmount" => 0.7f },
        { "forecastTime" => now + 3700, "windGust" => 9.0f, "precipitationAmount" => 0.9f }
    ]);
    var w = new WeatherStorage().read();
    Application.Storage.deleteValue("current_conditions");
    Application.Storage.deleteValue("hourly_forecast");
    return w.windGust == 7.0f && w.precipitationAmount == 0.7f;
}

(:test)
function testReadFillsGapsFromNearestPastSlot(logger as Test.Logger) as Boolean {
    var now = Time.now().value();
    Application.Storage.setValue("current_conditions", { "timestamp" => now - 60, "windGust" => 2.0f });
    Application.Storage.setValue("hourly_forecast", [
        { "forecastTime" => now - 7200, "precipitationAmount" => 0.1f },
        { "forecastTime" => now - 100,  "precipitationAmount" => 0.5f },
        { "forecastTime" => now + 3500, "precipitationAmount" => 0.9f }
    ]);
    var w = new WeatherStorage().read();
    Application.Storage.deleteValue("current_conditions");
    Application.Storage.deleteValue("hourly_forecast");
    // The value from current conditions wins; only the missing one is filled in.
    return w.windGust == 2.0f && w.precipitationAmount == 0.5f;
}

(:test)
function testReadExpiredConditionsUseLatestPastSlot(logger as Test.Logger) as Boolean {
    var now = Time.now().value();
    Application.Storage.setValue("current_conditions", { "timestamp" => now - 7200, "condition" => 40 });
    Application.Storage.setValue("hourly_forecast", [
        { "forecastTime" => now - 3700, "condition" => 1 },
        { "forecastTime" => now - 100,  "condition" => 2 },
        { "forecastTime" => now + 3500, "condition" => 3 }
    ]);
    var w = new WeatherStorage().read();
    Application.Storage.deleteValue("current_conditions");
    Application.Storage.deleteValue("hourly_forecast");
    return w.condition == 2;
}

(:test)
function testReadWithNothingStored(logger as Test.Logger) as Boolean {
    TestStorage.clear();
    var w = new WeatherStorage().read();
    return w.condition == null && w.temperature == null && w.observationLocationPosition == null;
}

(:test)
function testReadFreshConditions(logger as Test.Logger) as Boolean {
    var now = Time.now().value();
    TestStorage.clear();
    TestStorage.setWeather({
        "timestamp" => now - 600, "condition" => 3, "temperature" => 5, "highTemperature" => 8,
        "lowTemperature" => -2, "precipitationChance" => 60, "relativeHumidity" => 90,
        "feelsLikeTemperature" => 2.5f, "windBearing" => 45, "windSpeed" => 3.5f, "windGust" => 7.5f,
        "precipitationAmount" => 0.4f, "uvIndex" => 1.5f, "cityName" => "Kiruna",
        "observationLocationPosition" => [67.85f, 20.22f]
    }, null);
    var w = new WeatherStorage().read();
    var ok = w.condition == 3 && w.temperature == 5 && w.highTemperature == 8 && w.lowTemperature == -2
        && w.precipitationChance == 60 && w.relativeHumidity == 90 && w.feelsLikeTemperature == 2.5f
        && w.windBearing == 45 && w.windSpeed == 3.5f && w.windGust == 7.5f && w.precipitationAmount == 0.4f
        && w.uvIndex == 1.5f && w.cityName.equals("Kiruna")
        && w.observationTimestamp == now - 600; // no observation time: when it was stored
    var position = w.observationLocationPosition.toDegrees();
    ok = ok && position[0] > 67.8 && position[0] < 67.9 && position[1] > 20.2 && position[1] < 20.3;
    TestStorage.clear();
    return ok;
}

// Current conditions stay current until the forecast takes over
(:test)
function testReadKeepsConditionsUntilTheFirstForecastSlot(logger as Test.Logger) as Boolean {
    var now = Time.now().value();
    TestStorage.clear();
    TestStorage.setWeather({ "timestamp" => now - 7200, "temperature" => 5 },
                           [ { "forecastTime" => now + 600, "temperature" => 9 } ]);
    var waiting = new WeatherStorage().read().temperature == 5;
    TestStorage.setWeather({ "timestamp" => now - 7200, "temperature" => 5 },
                           [ { "forecastTime" => now - 600, "temperature" => 9 } ]);
    var taken = new WeatherStorage().read().temperature == 9;
    TestStorage.clear();
    return waiting && taken;
}

// An old reading still provides what the forecast lacks
(:test)
function testReadExpiredConditionsKeepWhatForecastsLack(logger as Test.Logger) as Boolean {
    var now = Time.now().value();
    TestStorage.clear();
    TestStorage.setWeather({ "timestamp" => now - 7200, "relativeHumidity" => 55, "highTemperature" => 12,
                             "uvIndex" => 3.0f, "cityName" => "Lund" },
                           [ { "forecastTime" => now - 100, "temperature" => 9 } ]);
    var w = new WeatherStorage().read();
    var ok = w.temperature == 9 && w.relativeHumidity == 55 && w.highTemperature == 12 && w.uvIndex == 3.0f
        && w.cityName.equals("Lund");
    TestStorage.clear();
    return ok;
}

(:test)
function testReadGivesUpOnDayOldForecasts(logger as Test.Logger) as Boolean {
    var now = Time.now().value();
    TestStorage.clear();
    TestStorage.setWeather({ "timestamp" => now - 200000, "temperature" => 5, "relativeHumidity" => 55 },
                           [ { "forecastTime" => now - 90000, "temperature" => 9 } ]);
    var w = new WeatherStorage().read();
    TestStorage.clear();
    return w.temperature == null && w.relativeHumidity == null;
}

// Garmin's own weather is copied into storage and read back
(:test)
function testStoreGarminWeather(logger as Test.Logger) as Boolean {
    TestStorage.clear();
    var garmin = Weather.getCurrentConditions();
    var storage = new WeatherStorage();
    storage.store();
    var ok = true;
    if (garmin == null) {
        ok = Application.Storage.getValue("current_conditions") == null;
    } else {
        var w = storage.read();
        ok = Application.Storage.getValue("current_conditions") != null
            && w.temperature == garmin.temperature && w.condition == garmin.condition
            && w.relativeHumidity == garmin.relativeHumidity;
    }
    TestStorage.clear();
    return ok;
}

// Unchanged weather is not written again, unless the settings changed
(:test)
function testStoreSkipsUnchangedWeather(logger as Test.Logger) as Boolean {
    if (Weather.getCurrentConditions() == null) { return true; }
    TestStorage.clear();
    var storage = new WeatherStorage();
    storage.store();
    Application.Storage.deleteValue("current_conditions");
    storage.store();
    var skipped = Application.Storage.getValue("current_conditions") == null;
    storage.invalidate();
    storage.store();
    var written = Application.Storage.getValue("current_conditions") != null;
    TestStorage.clear();
    return skipped && written;
}

import Toybox.Application;
import Toybox.Lang;
import Toybox.Test;
import Toybox.Time;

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

import Toybox.Application;
import Toybox.Background;
import Toybox.Lang;
import Toybox.Test;
import Toybox.Time;

// Unit tests for when the background weather service is woken.
// Run with: monkeyc --unit-test -d fenix7

(:test)
class ExposedApp extends Segment34App {
    function initialize() { Segment34App.initialize(); }
    function scheduleWeather() as Void { updateTemporalEvent(); }
}

(:test)
class ExposedServiceDelegate extends Segment34ServiceDelegate {
    function initialize() { Segment34ServiceDelegate.initialize(); }
    function movedFar(lat as Float, lon as Float) as Boolean { return locationChangedSignificantly(lat, lon); }
}

// Seconds until the next wake-up, or -1 if none is scheduled at a fixed interval
(:test)
class Schedule {
    static function interval() as Number {
        var next = Background.getTemporalEventRegisteredTime();
        if (next != null && next instanceof Time.Duration) { return (next as Time.Duration).value(); }
        return -1;
    }
}

(:test)
function testWeatherWakeups(logger as Test.Logger) as Boolean {
    TestStorage.clear();
    var settings = new TestSettings({ "weatherProvider" => 1, "owmRefreshInterval" => 3600 });
    var app = new ExposedApp();

    app.scheduleWeather();
    var ok = Schedule.interval() == 300; // nothing stored yet: fetch soon

    Application.Storage.setValue("wx_last_update", Time.now().value());
    app.scheduleWeather();
    ok = ok && Schedule.interval() == 3600;

    settings.set({ "weatherProvider" => 2 });
    app.scheduleWeather();
    ok = ok && Schedule.interval() == 3600;

    settings.set({ "weatherProvider" => 0 }); // Garmin weather needs no service
    app.scheduleWeather();
    ok = ok && Background.getTemporalEventRegisteredTime() == null;

    settings.restore();
    TestStorage.clear();
    return ok;
}

// After a settings change the next fetch starts from scratch
(:test)
function testSettingsChangeClearsWeatherState(logger as Test.Logger) as Boolean {
    var dropped = ["wx_last_update", "wx_error", "owm_forecast_high", "owm_forecast_low", "rain_forecast"];
    var settings = new TestSettings({ "weatherProvider" => 1 });
    for (var i = 0; i < dropped.size(); i++) { Application.Storage.setValue(dropped[i] as String, 1); }
    TestStorage.setWeather({ "temperature" => 7 }, null);

    new ExposedApp().onSettingsChanged();

    var ok = Application.Storage.getValue("current_conditions") != null // still shown meanwhile
        && Schedule.interval() == 300;
    for (var i = 0; i < dropped.size(); i++) {
        ok = ok && Application.Storage.getValue(dropped[i] as String) == null;
    }
    Background.deleteTemporalEvent();
    settings.restore();
    TestStorage.clear();
    return ok;
}

// A fetch happens before the interval is up if the watch has moved about half a degree
(:test)
function testSignificantLocationChange(logger as Test.Logger) as Boolean {
    TestStorage.clear();
    var delegate = new ExposedServiceDelegate();
    var ok = !delegate.movedFar(59.0, 18.0); // nothing stored to compare with
    TestStorage.setWeather({ "observationLocationPosition" => [59.0f, 18.0f] }, null);
    ok = ok && !delegate.movedFar(59.0, 18.0) && !delegate.movedFar(59.4, 17.6)
        && delegate.movedFar(59.6, 18.0) && delegate.movedFar(59.0, 17.4) && delegate.movedFar(-59.0, 18.0);
    TestStorage.clear();
    return ok;
}

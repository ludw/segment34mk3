import Toybox.Lang;
import Toybox.Test;
import Toybox.Application;
import Toybox.Time;

// Unit tests for temperature formatting.
// Run with: monkeyc --unit-test -d fenix7

(:test)
function testFahrenheitIsNotTruncated(logger as Test.Logger) as Boolean {
    // 21 C = 69.8 F, -7 C = 19.4 F
    return formatTemperature(convertTemperature(21, "F"), false, "F").equals("70")
        && formatTemperature(convertTemperature(-7, "F"), false, "F").equals("19")
        && formatTemperature(convertTemperature(100, "F"), true, "F").equals("212F");
}

(:test)
function testTemperatureIsRounded(logger as Test.Logger) as Boolean {
    return formatTemperature(21.9f, true, "C").equals("22C")
        && formatTemperature(-0.9f, false, "C").equals("-1")
        && formatTemperature(convertTemperature(21, "C"), false, "C").equals("21");
}

(:test)
function testWindSpeedUnits(logger as Test.Logger) as Boolean {
    // m/s, km/h, mph, knots, beaufort
    var expected = ["10", "36", "22", "19", "5"];
    for (var unit = 0; unit < 5; unit++) {
        if (!formatWindSpeed(10.0f, unit).equals(expected[unit])) { return false; }
    }
    return true;
}

(:test)
function testBeaufortScale(logger as Test.Logger) as Boolean {
    var limits = [0.5f, 1.5f, 3.3f, 5.5f, 7.9f, 10.7f, 13.8f, 17.1f, 20.7f, 24.4f, 28.4f, 32.6f];
    if (!formatWindSpeed(0.0f, 4).equals("0")) { return false; }
    for (var force = 1; force <= 12; force++) {
        if (!formatWindSpeed(limits[force - 1] + 0.1f, 4).equals(force.toString())) { return false; }
    }
    return true;
}

(:test)
function testPressureUnits(logger as Test.Logger) as Boolean {
    return formatPressure(1000.0f, 4, 0).equals("1000")     // hPa
        && formatPressure(1000.0f, 4, 1).equals("750")      // mmHg
        && formatPressure(1000.0f, 4, 2).equals("29.5")     // inHg
        && formatPressure(1000.0f, 5, 2).equals("29.53");
}

(:test)
function testDistanceFitsItsField(logger as Test.Logger) as Boolean {
    return formatDistanceByWidth(5.0f, 3).equals("5.0") && formatDistanceByWidth(42.6f, 3).equals("43")
        && formatDistanceByWidth(42.6f, 4).equals("42.6") && formatDistanceByWidth(100.7f, 4).equals("100")
        && formatDistanceByWidth(5.0f, 5).equals("005.0") && formatDistanceByWidth(1234.5f, 5).equals("01234");
}

(:test)
function testGoalPercent(logger as Test.Logger) as Boolean {
    return goalPercent(0, 100) == 0 && goalPercent(50, 0) == 0 && goalPercent(1, 3) == 33
        && goalPercent(2, 3) == 67 && goalPercent(150, 100) == 150;
}

(:test)
function testSunTimeFormats(logger as Test.Logger) as Boolean {
    var moment = Time.today().add(new Time.Duration(13 * 3600 + 5 * 60)) as Time.Moment; // 13:05 local
    return formatSunTime(moment, 4, true, 0).equals("1305") && formatSunTime(moment, 5, true, 0).equals("13:05")
        && formatSunTime(moment, 5, false, 0).equals("01:05")
        && formatSunTime(null, 5, true, 0).equals(Application.loadResource(Rez.Strings.LABEL_NA));
}

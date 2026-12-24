import Toybox.Lang;
import Toybox.Test;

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

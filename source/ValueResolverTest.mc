import Toybox.Lang;
import Toybox.Test;

// A field setting that is not a whole number shows nothing; it must never crash the face.
// Run with: monkeyc --unit-test -d fenix7

(:test)
function testNonNumberFieldTypeShowsNothing(logger as Test.Logger) as Boolean {
    var resolver = new ValueResolver(new WeatherDisplayHelper(), new DataHelper());
    var odd = [ "30", 30.0, 30l, null ] as Array;
    for (var i = 0; i < odd.size(); i++) {
        var type = odd[i] as Number;
        if (!resolver.getValueByType(type, 5).equals("")) { return false; }
        if (!resolver.getValueByTypeWithUnit(type, 5).equals("")) { return false; }
    }
    return true;
}

// Stands in for activity data the watch does not have.
(:test)
class FixedCaloriesDataHelper extends DataHelper {
    var calories as String;
    function initialize(value as String) { DataHelper.initialize(); calories = value; }
    function getCaloriesFormatted() as String { return calories; }
}

(:test)
function testNoUnitWithoutAValue(logger as Test.Logger) as Boolean {
    var none = new ValueResolver(new WeatherDisplayHelper(), new FixedCaloriesDataHelper(""));
    var some = new ValueResolver(new WeatherDisplayHelper(), new FixedCaloriesDataHelper("123"));
    return none.getValueByTypeWithUnit(10, 10).equals("")
        && some.getValueByTypeWithUnit(10, 10).equals("123 KCAL");
}

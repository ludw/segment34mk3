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

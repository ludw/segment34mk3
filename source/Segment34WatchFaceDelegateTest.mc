import Toybox.Application;
import Toybox.Lang;
import Toybox.System;
import Toybox.Test;
import Toybox.WatchUi;

// Unit tests for touch and hold on the watchface.
// Run with: monkeyc --unit-test -d fenix7

(:test)
class AreaRecordingDelegate extends Segment34Delegate {
    var pressed as String = "";
    function initialize(view as Segment34View) { Segment34Delegate.initialize(view); }
    function handlePress(areaSetting as String) { pressed = areaSetting; }
}

(:test)
class FakeClick {
    hidden var _coordinates as Array;
    function initialize(x as Number, y as Number) { _coordinates = [x, y]; }
    function getCoordinates() as Array { return _coordinates; }
}

(:test)
function testPressAreas(logger as Test.Logger) as Boolean {
    var settings = new TestSettings({});
    var width = System.getDeviceSettings().screenWidth;
    var height = System.getDeviceSettings().screenHeight;
    var cases = [
        [width / 2, 1, "pressToOpenTop"],
        [width / 2, height / 2, "pressToOpenMiddle"],
        [1, height - 1, "pressToOpenBottomLeft"],
        [width / 2, height - 1, "pressToOpenBottomCenter"],
        [width - 1, height - 1, "pressToOpenBottomRight"]
    ];
    var delegate = new AreaRecordingDelegate(new TestView());
    var ok = true;
    for (var i = 0; i < cases.size(); i++) {
        var click = new FakeClick(cases[i][0] as Number, cases[i][1] as Number);
        delegate.onPress(click as Object as WatchUi.ClickEvent);
        if (!delegate.pressed.equals(cases[i][2])) {
            logger.debug("expected " + cases[i][2] + " got " + delegate.pressed);
            ok = false;
        }
    }
    settings.restore();
    return ok;
}

// The "change theme" action goes night, day, automatic
(:test)
function testPressCyclesTheTheme(logger as Test.Logger) as Boolean {
    var settings = new TestSettings({ "pressToOpenTop" => -1 });
    var view = new TestView();
    var delegate = new Segment34Delegate(view);
    var expected = [ [1, "NIGHT THEME"], [0, "DAY THEME"], [-1, "THEME AUTO"] ];
    var ok = view.nightModeOverride == -1;
    for (var i = 0; i < expected.size(); i++) {
        delegate.handlePress("pressToOpenTop");
        view.forceDataRefresh();
        var dc = view.render();
        ok = ok && view.nightModeOverride == expected[i][0] && dc.drew(expected[i][1] as String);
    }
    settings.restore();
    return ok;
}

(:test)
function testPressCountsUpAndDown(logger as Test.Logger) as Boolean {
    TestStorage.setCounter(10);
    var settings = new TestSettings({ "pressToOpenTop" => -2, "pressToOpenMiddle" => -3, "leftValueShows" => 68 });
    var view = new TestView();
    var delegate = new Segment34Delegate(view);
    var ok = view.render().drew("10");
    delegate.handlePress("pressToOpenTop");
    delegate.handlePress("pressToOpenTop");
    ok = ok && Application.Storage.getValue("dailyCounter") == 12 && view.render().drew("12");
    delegate.handlePress("pressToOpenMiddle");
    ok = ok && Application.Storage.getValue("dailyCounter") == 11 && view.render().drew("11");
    settings.restore();
    TestStorage.clear();
    return ok;
}

// "Nothing" must do nothing
(:test)
function testPressWithNoAction(logger as Test.Logger) as Boolean {
    TestStorage.setCounter(10);
    var settings = new TestSettings({ "pressToOpenTop" => 0 });
    var view = new TestView();
    new Segment34Delegate(view).handlePress("pressToOpenTop");
    var ok = view.nightModeOverride == -1 && Application.Storage.getValue("dailyCounter") == 10;
    settings.restore();
    TestStorage.clear();
    return ok;
}

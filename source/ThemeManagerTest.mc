import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Test;
import Toybox.Time;
import Toybox.UserProfile;
import Toybox.Weather;

// Unit tests for the color themes and when the night theme is used.
// Run with: monkeyc --unit-test -d fenix7

(:test)
class ThemeFixture {
    static const WHITE_ON_BLACK = 12;
    static const BLACK_ON_WHITE = 13;

    // The clock color of the theme in use: white on theme 12, black on theme 13
    static function clockColor(nightModeOverride as Number, theme as Number, nightTheme as Number,
                               activation as Number, weather as StoredWeather?) as Graphics.ColorType {
        var themes = new ThemeManager();
        themes.update(nightModeOverride, theme, nightTheme, activation, "", "", weather);
        return themes.colors[1];
    }

    static function customTheme(first as String) as String {
        var theme = first;
        for (var i = 1; i < 13; i++) { theme += ",#0000" + (16 + i).format("%X"); }
        return theme;
    }
}

(:test)
function testEveryThemeHasAllItsColors(logger as Test.Logger) as Boolean {
    for (var theme = 0; theme <= 23; theme++) {
        var themes = new ThemeManager();
        themes.update(-1, theme, -1, 0, "", "", null);
        if (themes.colors.size() != 13 || !themes.infoMessage.equals("")) {
            logger.debug("theme " + theme);
            return false;
        }
    }
    var unknown = new ThemeManager();
    unknown.update(-1, 24, -1, 0, "", "", null);
    return unknown.colors.size() == 13 && unknown.infoMessage.equals("THEME ERROR");
}

(:test)
function testCustomThemes(logger as Test.Logger) as Boolean {
    var first = ThemeFixture.customTheme("#112233");
    var second = ThemeFixture.customTheme("#445566");
    var themes = new ThemeManager();
    themes.update(-1, 30, -1, 0, first, second, null);
    var ok = themes.colors.size() == 13 && themes.colors[0] == 0x112233 && themes.colors[12] == 0x00001C;
    themes.resetNightMode();
    themes.update(-1, 31, -1, 0, first, second, null);
    ok = ok && themes.colors[0] == 0x445566 && themes.infoMessage.equals("");
    themes.resetNightMode();
    themes.update(-1, 30, -1, 0, "#112233,#000000", second, null); // too short
    return ok && themes.infoMessage.equals("THEME ERROR");
}

// The manual day/night override from the press-and-hold action
(:test)
function testNightThemeOverride(logger as Test.Logger) as Boolean {
    var day = ThemeFixture.WHITE_ON_BLACK;
    var night = ThemeFixture.BLACK_ON_WHITE;
    return ThemeFixture.clockColor(0, day, night, 0, null) == 0xFFFFFF
        && ThemeFixture.clockColor(1, day, night, 0, null) == 0x000000
        && ThemeFixture.clockColor(1, day, -1, 0, null) == 0xFFFFFF; // no night theme set
}

// Colors are only worked out again when day turns into night, or after a settings change
(:test)
function testThemeChangeNeedsAReset(logger as Test.Logger) as Boolean {
    var themes = new ThemeManager();
    themes.update(-1, ThemeFixture.WHITE_ON_BLACK, -1, 0, "", "", null);
    themes.update(-1, ThemeFixture.BLACK_ON_WHITE, -1, 0, "", "", null);
    var kept = themes.colors[1] == 0xFFFFFF;
    themes.resetNightMode();
    themes.update(-1, ThemeFixture.BLACK_ON_WHITE, -1, 0, "", "", null);
    return kept && themes.colors[1] == 0x000000;
}

// Night theme from sunset to sunrise
(:test)
function testNightThemeFollowsTheSun(logger as Test.Logger) as Boolean {
    var day = ThemeFixture.WHITE_ON_BLACK;
    var night = ThemeFixture.BLACK_ON_WHITE;
    var weather = TestPlaces.here();
    var now = Time.now();
    var dark = now.lessThan(Weather.getSunrise(weather.observationLocationPosition, now))
        || now.greaterThan(Weather.getSunset(weather.observationLocationPosition, now));
    return ThemeFixture.clockColor(-1, day, night, 2, weather) == (dark ? 0x000000 : 0xFFFFFF)
        && ThemeFixture.clockColor(-1, day, night, 2, null) == 0xFFFFFF; // no location: day
}

// Night theme while the user sleeps, or from two hours before that
(:test)
function testNightThemeFollowsSleepTimes(logger as Test.Logger) as Boolean {
    var profile = UserProfile.getProfile();
    if (profile.wakeTime == null || profile.sleepTime == null) { return true; }
    var wake = profile.wakeTime.value();
    var ok = true;
    for (var activation = 0; activation <= 1; activation++) {
        var sleep = profile.sleepTime.value();
        if (activation == 1) { sleep = (sleep - 7200 + 86400) % 86400; }
        var now = Time.now().value() - Time.today().value();
        var asleep = sleep > wake ? (now > sleep || now < wake) : (now > sleep && now < wake);
        var color = ThemeFixture.clockColor(-1, ThemeFixture.WHITE_ON_BLACK, ThemeFixture.BLACK_ON_WHITE, activation, null);
        ok = ok && color == (asleep ? 0x000000 : 0xFFFFFF);
    }
    return ok;
}

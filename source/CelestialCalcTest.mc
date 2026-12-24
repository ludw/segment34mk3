import Toybox.Test;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Time;

// Unit tests for CelestialCalc moon calculations.
// Run with: monkeyc --unit-test -d fenix7

// ── Julian day tests ──────────────────────────────────────────────────────────

(:test)
function testJulianDay2000Jan15(logger as Test.Logger) as Boolean {
    return julianDay(2000, 1, 15) == 2451559;
}

(:test)
function testJulianDay2024Jun21(logger as Test.Logger) as Boolean {
    return julianDay(2024, 6, 21) == 2460483;
}

(:test)
function testJulianDay2025Jan1(logger as Test.Logger) as Boolean {
    return julianDay(2025, 1, 1) == 2460677;
}

// ── Moon illumination % tests ──────────────────────────────────────────────────
// Known new moons: 2024-01-11, 2024-02-10, 2025-01-29
// Known full moons: 2024-01-25, 2024-06-22

(:test)
function testMoonIlluminationNewMoon(logger as Test.Logger) as Boolean {
    var illum = moonIlluminationPercent(2024, 1, 11);
    return illum >= 0 && illum <= 3;
}

(:test)
function testMoonIlluminationFullMoon(logger as Test.Logger) as Boolean {
    var illum = moonIlluminationPercent(2024, 6, 22);
    return illum >= 97 && illum <= 100;
}

(:test)
function testMoonIlluminationQuarter(logger as Test.Logger) as Boolean {
    // Real first quarter. The mean-moon model drifts up to ~half a day
    // from the true moon, which is ~5-6% illumination at this phase.
    var illum = moonIlluminationPercent(2024, 6, 14);
    return illum >= 40 && illum <= 60;
}

(:test)
function testMoonIlluminationRange(logger as Test.Logger) as Boolean {
    var valid = true;
    for (var m = 1; m <= 12; m += 1) {
        for (var d = 1; d <= 28; d += 5) {
            var illum = moonIlluminationPercent(2025, m, d);
            if (illum < 0 || illum > 100) { valid = false; }
        }
    }
    return valid;
}

// ── Moon phase index tests (same values as old FormatUtils.moonPhase) ─────────

(:test)
function testMoonPhaseNewMoon(logger as Test.Logger) as Boolean {
    return moonPhaseIndex(2024, 1, 11, 0) == 0;
}

(:test)
function testMoonPhaseFullMoon(logger as Test.Logger) as Boolean {
    return moonPhaseIndex(2024, 6, 22, 0) == 4;
}

(:test)
function testMoonPhaseSouthernHemisphere(logger as Test.Logger) as Boolean {
    var north = moonPhaseIndex(2024, 6, 14, 0);
    var south = moonPhaseIndex(2024, 6, 14, 1);
    return south == ((8 - north) % 8);
}

(:test)
function testMoonPhaseMayTheFourth(logger as Test.Logger) as Boolean {
    return moonPhaseIndex(2024, 5, 4, 0) == 8;
}

// ── Real-world 2026 event tests ──────────────────────────────────────────────
// Source: published Umeå, Sweden ephemeris (local CET/CEST), converted to the
// UTC calendar date the app now uses. moonPhaseIndex/moonIlluminationPercent
// take a UTC date, so these dates are the event's UTC day, not its local day.
//
//   Event           Local (Umeå)        -> UTC
//   New Moon        2026-01-18 20:52    -> 2026-01-18 19:52
//   First Quarter   2026-01-26 05:47    -> 2026-01-26 04:47
//   Full Moon       2026-02-01 23:09    -> 2026-02-01 22:09
//   Third Quarter   2026-02-09 13:43    -> 2026-02-09 12:43
//   Full Moon       2026-06-30 01:56    -> 2026-06-29 23:56  (crosses UTC day)
//   New Moon        2026-08-12 19:36    -> 2026-08-12 17:36  (solar eclipse)
//   Full Moon       2026-08-28 06:18    -> 2026-08-28 04:18  (lunar eclipse)

(:test)
function testMoonPhase2026JanNewMoon(logger as Test.Logger) as Boolean {
    return moonPhaseIndex(2026, 1, 18, 0) == 0;
}

(:test)
function testMoonPhase2026JanFirstQuarter(logger as Test.Logger) as Boolean {
    return moonPhaseIndex(2026, 1, 26, 0) == 2;
}

(:test)
function testMoonPhase2026FebFullMoon(logger as Test.Logger) as Boolean {
    return moonPhaseIndex(2026, 2, 1, 0) == 4;
}

(:test)
function testMoonPhase2026FebThirdQuarter(logger as Test.Logger) as Boolean {
    return moonPhaseIndex(2026, 2, 9, 0) == 6;
}

// The local event time (2026-06-30 01:56 CEST) falls on a different calendar
// day than its UTC equivalent (2026-06-29 23:56) - this is the exact class of
// off-by-one-day bug the UTC-vs-local fix addresses.
(:test)
function testMoonPhase2026JunFullMoonUtcDayBoundary(logger as Test.Logger) as Boolean {
    return moonPhaseIndex(2026, 6, 29, 0) == 4;
}

(:test)
function testMoonPhase2026AugEclipseNewMoon(logger as Test.Logger) as Boolean {
    return moonPhaseIndex(2026, 8, 12, 0) == 0;
}

(:test)
function testMoonPhase2026AugEclipseFullMoon(logger as Test.Logger) as Boolean {
    return moonPhaseIndex(2026, 8, 28, 0) == 4;
}

(:test)
function testMoonIllumination2026AugEclipseNewMoon(logger as Test.Logger) as Boolean {
    var illum = moonIlluminationPercent(2026, 8, 12);
    return illum >= 0 && illum <= 3;
}

(:test)
function testMoonIllumination2026AugEclipseFullMoon(logger as Test.Logger) as Boolean {
    var illum = moonIlluminationPercent(2026, 8, 28);
    return illum >= 97 && illum <= 100;
}
// ── Civil twilight and golden hour ────────────────────────────────────────────
// Expected offsets come from the hour-angle equation with the true solar declination:
// seconds between sunrise/sunset and the sun passing -6 (twilight) or +6 (golden hour) degrees.

(:test)
function testCivilTwilightSouthernHemisphere(logger as Test.Logger) as Boolean {
    // Sydney, December solstice: half day 25941 s, civil dawn 1750 s before sunrise.
    var res = getCivilTwilight(-33.9d, new Time.Moment(1000000), new Time.Moment(1000000 + 2 * 25941)) as Array;
    var dawn = 1000000 - (res[0] as Time.Moment).value();
    var dusk = (res[1] as Time.Moment).value() - (1000000 + 2 * 25941);
    return dawn > 1690 && dawn < 1810 && dusk > 1690 && dusk < 1810;
}

(:test)
function testGoldenHourSouthernHemisphere(logger as Test.Logger) as Boolean {
    // Sydney, equinox: half day 21841 s, sun reaches +6 degrees 1977 s after sunrise.
    var res = getSolarHorizonEvent(-33.9f, new Time.Moment(1000000), new Time.Moment(1000000 + 2 * 21841), 6.0f) as Array;
    var rise = (res[0] as Time.Moment).value() - 1000000;
    var set = (1000000 + 2 * 21841) - (res[1] as Time.Moment).value();
    return rise > 1917 && rise < 2037 && set > 1917 && set < 2037;
}

(:test)
function testCivilTwilightNorthernHemisphere(logger as Test.Logger) as Boolean {
    // Stockholm, June: half day 33498 s, civil dawn 5486 s before sunrise.
    var res = getCivilTwilight(59.3d, new Time.Moment(1000000), new Time.Moment(1000000 + 2 * 33498)) as Array;
    var dawn = 1000000 - (res[0] as Time.Moment).value();
    return dawn > 5426 && dawn < 5546;
}

// ── Next sun event ───────────────────────────────────────────────────────────

// The next of sunrise (true) and sunset (false), seen at different times of a day
(:test)
function testNextEventThroughTheDay(logger as Test.Logger) as Boolean {
    var rise = new Time.Moment(6 * 3600);
    var set = new Time.Moment(18 * 3600);
    var riseTomorrow = new Time.Moment(30 * 3600);
    var setTomorrow = new Time.Moment(42 * 3600);
    var early = getNextEvent(rise, set, riseTomorrow, setTomorrow, new Time.Moment(3 * 3600));
    var noon = getNextEvent(rise, set, riseTomorrow, setTomorrow, new Time.Moment(12 * 3600));
    var late = getNextEvent(rise, set, riseTomorrow, setTomorrow, new Time.Moment(21 * 3600));
    return early[0].value() == rise.value() && early[1] == true
        && noon[0].value() == set.value() && noon[1] == false
        && late[0].value() == riseTomorrow.value() && late[1] == true
        && getNextEvent(rise, null, riseTomorrow, setTomorrow, rise).size() == 0;
}

(:test)
function testSunCalculationsNeedALocation(logger as Test.Logger) as Boolean {
    var nowhere = new StoredWeather();
    return getNextSunEvent(null).size() == 0 && getNextSunEvent(nowhere).size() == 0
        && getNextCivilTwilightEvent(null).size() == 0 && getNextCivilTwilightEvent(nowhere).size() == 0
        && getGoldenHour(null).size() == 0 && getGoldenHour(nowhere).size() == 0
        && hoursToNextSunEvent(nowhere).equals("");
}

// Decimals only while the wait is under ten hours
(:test)
function testHoursToNextSunEvent(logger as Test.Logger) as Boolean {
    var weather = TestPlaces.here();
    var event = getNextSunEvent(weather);
    var seconds = (event[0] as Time.Moment).value() - Time.now().value();
    var shown = hoursToNextSunEvent(weather);
    var hours = shown.toFloat();
    return seconds >= 0 && hours > seconds / 3600.0 - 1.01 && hours < seconds / 3600.0 + 0.1
        && (shown.find(".") != null) == (seconds < 36000);
}

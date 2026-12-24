import Toybox.Activity;
import Toybox.Application;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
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

// --- Every field type code reaches its source ---

// Data sources that answer with their own name
(:test)
class NamingDataHelper extends DataHelper {
    function initialize() { DataHelper.initialize(); }
    function getActiveMinutesWeekFormatted() as String { return "activeMinutesWeek"; }
    function getDailyActiveMinutesFormatted() as String { return "activeMinutesDay"; }
    function getDailyDistanceFormatted(isMetric as Boolean, width as Number) as String { return "dailyDistance"; }
    function getFloorsClimbedFormatted() as String { return "floors"; }
    function getMetersClimbedFormatted() as String { return "metersClimbed"; }
    function getRecoveryTimeVal(numberFormat as String) as String { return "recovery"; }
    function getVo2RunFormatted() as String { return "vo2run"; }
    function getVo2BikeFormatted() as String { return "vo2bike"; }
    function getRespirationRateFormatted() as String { return "respiration"; }
    function getHeartRateFormatted() as String { return "heartRate"; }
    function getCaloriesFormatted() as String { return "calories"; }
    function getAltitudeMFormatted() as String { return "altitudeM"; }
    function getStressFormatted() as String { return "stress"; }
    function getBBFormatted() as String { return "bodyBattery"; }
    function getAltitudeFtFormatted() as String { return "altitudeFt"; }
    function getStepsFormatted(width as Number) as String { return "steps"; }
    function getRawDistanceMFormatted() as String { return "distanceM"; }
    function getWheelchairPushesFormatted() as String { return "pushes"; }
    function getWeeklyDistanceFromComplication(isRun as Boolean, conversionFactor as Float, width as Number) as String {
        return isRun ? "weeklyRun" : "weeklyBike";
    }
    function getTrainingStatusVal() as String { return "training"; }
    function getWeightKgFormatted(width as Number) as String { return "weightKg"; }
    function getWeightLbsFormatted() as String { return "weightLbs"; }
    function getActiveCaloriesFormatted() as String { return "activeCalories"; }
    function getWeeklyDistance() as Number { return 1234500; } // cm
    function getBatteryDaysFormatted() as String { return "batteryDays"; }
    function getNotificationCountFormatted() as String { return "notifications"; }
    function getSolarIntensityFormatted() as String { return "solar"; }
    function getCalendarEventVal(width as Number) as String { return "calendar"; }
    function getActiveTotalCaloriesFormatted() as String { return "totalCalories"; }
    function getPulseOxVal(numberFormat as String) as String { return "pulseOx"; }
    function getLocationDecDegFormatted() as String { return "location"; }
    function getLocationMgrsFormatted() as String { return "mgrs"; }
    function getLocationAccuracyFormatted(width as Number) as String { return "accuracy"; }
    function getCgmReading() as String { return "cgm"; }
    function getCgmAge() as String { return "cgmAge"; }
    function getRestingHeartRateFormatted() as String { return "restingHeartRate"; }
    function getRecentActivityDistFormatted(complicationType as Number, distFactor as Float, width as Number) as String {
        return "recent" + complicationType;
    }
    function getActiveHoursWeekFormatted() as String { return "activeHoursWeek"; }
    function getDailyCounterFormatted(today as Time.Gregorian.Info) as String { return "counter"; }
    function getSleepScoreFormatted() as String { return "sleepScore"; }
}

(:test)
class NamingWeatherHelper extends WeatherDisplayHelper {
    function initialize() { WeatherDisplayHelper.initialize(); }
    function getSensorTemperatureFormatted() as String { return "sensorTemperature"; }
    function getSunriseOrSunsetFormatted(complicationType as Number, width as Number, nowMoment as Time.Moment) as String {
        return "sun" + complicationType;
    }
    function getHighTempFormatted() as String { return "high"; }
    function getLowTempFormatted() as String { return "low"; }
    function getTemperature() as String { return "temperature"; }
    function getPrecipFormatted(width as Number) as String { return "precipitation"; }
    function getNextSunEventFormatted(width as Number) as String { return "nextSunEvent"; }
    function getUVIndex() as String { return "uv"; }
    function getHumidity() as String { return "humidity"; }
    function getFeelsLike() as String { return "feelsLike"; }
    function getMaxUvIndexNext8h() as String { return "maxUv"; }
    function getWeatherLine(isLine1 as Boolean, format as String) as String { return (isLine1 ? "line1 " : "line2 ") + format; }
    function getCivilTwilightFormatted(complicationType as Number, width as Number) as String { return "twilight" + complicationType; }
    function getNextCivilTwilightEventFormatted(width as Number) as String { return "nextTwilight"; }
    function getGoldenHourFormatted(complicationType as Number, width as Number) as String { return "golden" + complicationType; }
}

(:test)
class ResolverFixture {
    // A resolver on the naming sources, with the given date format, timezones and units
    static function resolver(metric as Boolean, fontSize as Number) as ValueResolver {
        var resolver = new ValueResolver(new NamingWeatherHelper(), new NamingDataHelper());
        resolver.configure(true, 0, 0, 60, 330, "one", "two", 1, "y", 0, fontSize, metric, 0, true,
                           "format1", "format2", 39, 40, 10, 0, 0, 0);
        var now = Time.now();
        resolver.setWeatherData(null, "C", now, Time.Gregorian.info(now, Time.FORMAT_SHORT));
        return resolver;
    }

    static function check(logger as Test.Logger, resolver as ValueResolver, expected as Dictionary) as Boolean {
        var codes = expected.keys();
        var ok = true;
        for (var i = 0; i < codes.size(); i++) {
            var value = resolver.getValueByType(codes[i] as Number, 5);
            if (!value.equals(expected[codes[i]])) {
                logger.debug("type " + codes[i] + " gave " + value + ", expected " + expected[codes[i]]);
                ok = false;
            }
        }
        return ok;
    }
}

(:test)
function testEveryFieldTypeReachesItsSource(logger as Test.Logger) as Boolean {
    var expected = {
        0 => "activeMinutesWeek", 1 => "activeMinutesDay", 2 => "dailyDistance", 3 => "floors",
        4 => "metersClimbed", 5 => "recovery", 6 => "vo2run", 7 => "vo2bike", 8 => "respiration",
        9 => "heartRate", 10 => "calories", 11 => "altitudeM", 12 => "stress", 13 => "bodyBattery",
        14 => "altitudeFt", 16 => "steps", 17 => "distanceM", 18 => "pushes", 19 => "weeklyRun",
        20 => "weeklyBike", 21 => "training", 23 => "weightKg", 24 => "weightLbs",
        25 => "activeCalories", 31 => "batteryDays", 32 => "notifications", 33 => "solar",
        34 => "sensorTemperature", 35 => "sun35", 36 => "sun36", 39 => "high", 40 => "low",
        41 => "temperature", 42 => "precipitation", 43 => "nextSunEvent", 45 => "calendar",
        46 => "totalCalories", 47 => "pulseOx", 48 => "location", 49 => "mgrs", 50 => "accuracy",
        51 => "uv", 52 => "humidity", 53 => "cgm", 54 => "cgmAge", 55 => "feelsLike",
        57 => "restingHeartRate", 58 => "recent58", 59 => "recent59", 60 => "line1 format1",
        61 => "line2 format2", 62 => "activeHoursWeek", 63 => "twilight63", 64 => "twilight64",
        65 => "recent65", 66 => "recent66", 67 => "recent67", 68 => "counter", 69 => "nextTwilight",
        72 => "golden72", 73 => "golden73", 75 => "maxUv", 76 => "sleepScore"
    } as Dictionary;
    return ResolverFixture.check(logger, ResolverFixture.resolver(true, 0), expected);
}

// The types that the resolver works out itself
(:test)
function testComputedFieldTypes(logger as Test.Logger) as Boolean {
    var resolver = ResolverFixture.resolver(true, 0);
    var now = Time.now();
    var today = Time.Gregorian.info(now, Time.FORMAT_SHORT);
    var utc = Time.Gregorian.utcInfo(now, Time.FORMAT_SHORT);
    var alarms = System.getDeviceSettings().alarmCount;
    var expected = {
        -1 => today.year.toString(), // custom date format "y"
        27 => isoWeekNumber(today.year, today.month, today.day, 0).format("%d"),
        28 => "012.3", 29 => "012.3", // this week's distance in km
        30 => System.getSystemStats().battery.format("%d"),
        38 => alarms != null ? alarms.format("%d") : "0",
        56 => "", // no weather, so no sun events
        74 => moonIlluminationPercent(utc.year, utc.month, utc.day).format("%d")
    } as Dictionary;
    var ok = ResolverFixture.check(logger, resolver, expected);
    ok = ResolverFixture.check(logger, ResolverFixture.resolver(false, 0), { 28 => "007.7" } as Dictionary) && ok; // miles
    return ok && resolver.getValueByType(44, 5).substring(6, 7).equals("Z");
}

(:test)
function testSecondaryTimezoneFieldsUseTheirOwnOffset(logger as Test.Logger) as Boolean {
    var resolver = ResolverFixture.resolver(true, 0); // +1:00 and +5:30
    var one = secondaryTimezone(60, 5, true, 0, 0);
    var two = secondaryTimezone(330, 5, true, 0, 0);
    var first = resolver.getValueByType(15, 5);
    var second = resolver.getValueByType(37, 5);
    // Again, in case the minute changed in between
    return (first.equals(one) || first.equals(secondaryTimezone(60, 5, true, 0, 0)))
        && (second.equals(two) || second.equals(secondaryTimezone(330, 5, true, 0, 0)));
}

(:test)
function testPressureFieldsShowTheSensorReading(logger as Test.Logger) as Boolean {
    var resolver = ResolverFixture.resolver(true, 0);
    var info = Activity.getActivityInfo();
    var raw = (info has :rawAmbientPressure) ? info.rawAmbientPressure : null;
    var seaLevel = (info has :meanSeaLevelPressure) ? info.meanSeaLevelPressure : null;
    return resolver.getValueByType(22, 4).equals(raw != null ? formatPressure(raw / 100.0, 4, 0) : "")
        && resolver.getValueByType(26, 4).equals(seaLevel != null ? formatPressure(seaLevel / 100.0, 4, 0) : "");
}

(:test)
function testHiddenAndUnknownFieldTypesShowNothing(logger as Test.Logger) as Boolean {
    var resolver = ResolverFixture.resolver(true, 0);
    var codes = [-2, -5, 70, 71, 77, 100, 999];
    for (var i = 0; i < codes.size(); i++) {
        if (!resolver.getValueByType(codes[i], 5).equals("")) { return false; }
    }
    return resolver.getValueByType(10, 0).equals(""); // a field with no room
}

// --- Units and labels ---

(:test)
function testValuesWithUnits(logger as Test.Logger) as Boolean {
    var resolver = ResolverFixture.resolver(true, 0);
    var kcal = " " + Application.loadResource(Rez.Strings.UNIT_KCAL);
    var expected = {
        10 => "calories" + kcal, 25 => "activeCalories" + kcal, 46 => "totalCalories" + kcal,
        11 => "altitudeM " + Application.loadResource(Rez.Strings.UNIT_M),
        14 => "altitudeFt " + Application.loadResource(Rez.Strings.UNIT_FT),
        16 => "steps " + Application.loadResource(Rez.Strings.UNIT_STEPS),
        18 => "pushes " + Application.loadResource(Rez.Strings.UNIT_PUSHES),
        9 => "heartRate", 41 => "temperature"
    } as Dictionary;
    var codes = expected.keys();
    for (var i = 0; i < codes.size(); i++) {
        var value = resolver.getValueByTypeWithUnit(codes[i] as Number, 10);
        if (!value.equals(expected[codes[i]])) {
            logger.debug("type " + codes[i] + " gave " + value);
            return false;
        }
    }
    return true;
}

// Every value that can be put in a labelled field has a label, in both sizes and unit systems
(:test)
function testEveryLabelledFieldTypeHasALabel(logger as Test.Logger) as Boolean {
    var codes = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25,
                 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 45, 47, 50, 51, 52,
                 53, 54, 55, 56, 57, 58, 59, 62, 63, 64, 65, 66, 67, 68, 69, 72, 73, 74, 75, 76];
    var ok = true;
    var units = [true, false];
    for (var u = 0; u < 2; u++) {
        var resolver = ResolverFixture.resolver(units[u], 0);
        for (var i = 0; i < codes.size(); i++) {
            for (var size = 1; size <= 2; size++) {
                if (resolver.getLabelByType(codes[i], size).length() == 0) {
                    logger.debug("no label for type " + codes[i]);
                    ok = false;
                }
            }
        }
    }
    return ok;
}

(:test)
function testDistanceLabelsFollowTheUnitSetting(logger as Test.Logger) as Boolean {
    var codes = [2, 19, 20, 28, 65, 66];
    var metric = ResolverFixture.resolver(true, 0);
    var statute = ResolverFixture.resolver(false, 0);
    for (var i = 0; i < codes.size(); i++) {
        if (metric.getLabelByType(codes[i], 2).equals(statute.getLabelByType(codes[i], 2))) { return false; }
    }
    return true;
}

(:test)
function testFieldLabelSizes(logger as Test.Logger) as Boolean {
    var small = ResolverFixture.resolver(true, 0);
    var large = ResolverFixture.resolver(true, 1);
    small.updateActiveLabels([3, 3, 3, 0]);
    large.updateActiveLabels([3, 3, 3, 0]);
    // The left field is type 10 (calories); large text takes the short label
    return small.strLabelBottomLeft.equals(small.getLabelByType(10, 2))
        && large.strLabelBottomLeft.equals(large.getLabelByType(10, 1))
        && small.strLabelTopLeft.equals(small.getLabelByType(39, 1));
}

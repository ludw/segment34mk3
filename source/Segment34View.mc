import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;
import Toybox.Time;
import Toybox.Weather;
import Toybox.Complications;
using Toybox.Position;

// Color theme index constants — module-level so all helper classes can reference them.
enum colorNames {
    bg = 0,
    clock,
    clockBg,
    outline,
    dataVal,
    fieldBg,
    fieldLbl,
    date,
    dateDim,
    notif,
    stress,
    bodybatt,
    moon
}

(:background_excluded)
class Segment34View extends WatchUi.WatchFace {

    hidden var visible as Boolean = true;
    hidden var screenHeight as Number;
    hidden var screenWidth as Number;
    (:initialized) hidden var clockHeight as Number;
    (:initialized) hidden var clockWidth as Number;
    (:initialized) hidden var labelHeight as Number;
    (:initialized) hidden var labelMargin as Number;
    (:initialized) hidden var tinyDataHeight as Number;
    (:initialized) hidden var smallDataHeight as Number;
    (:initialized) hidden var largeDataHeight as Number;
    (:initialized) hidden var largeDataWidth as Number;
    (:initialized) hidden var bottomDataWidth as Number;
    (:initialized) hidden var baseX as Number;
    (:initialized) hidden var baseY as Number;
    hidden var centerX as Number;
    hidden var centerY as Number;
    hidden var marginX as Number;
    hidden var marginY as Number;
    hidden var halfMarginY as Number = 0;
    hidden var halfClockHeight as Number = 0;
    hidden var halfClockWidth as Number = 0;
    hidden var aboveLine2Adjustment as Number = 0;
    hidden var barBottomAdj as Number = 0;
    hidden var bottomFiveAdj as Number = 0;
    hidden var fieldSpaceingAdj as Number = 0;
    hidden var textSideAdj as Number = 0;
    hidden var secondsClipWidth as Number = 24;
    hidden var iconYAdj as Number = 3;
    hidden var bottomFiveXAdj as Number = 0; // Shifts the 5-digit bottom field left to make room for the battery
    hidden var bottomFiveStepAdj as Number = 0; // Extra icon spacing reserved for that battery
    hidden var batteryXAdj as Number = 0; // Battery icon offset from centerX when sharing the bottom row
    hidden var bottomIconYAdj as Number = 0; // Offset for the icons flanking the 5-digit bottom field
    hidden var batteryStepWidth as Number = 0; // Small font: icon spacing around the battery when the bottom field is hidden (0 = icons stay above it)
    hidden var batteryHiddenYAdj as Number = 0; // Battery (and the icons beside it) offset when the bottom field is hidden
    hidden var batteryYAdj as Number = 0; // Battery icon offset from bottomFiveY when sharing the bottom row
    hidden var graphBarWidth as Number = 2;
    hidden var graphBarSpacing as Number = 2;
    hidden var graphHeight as Number = 20;
    hidden var graphTargetWidth as Number = 40;
    hidden var graphHalfWidth as Number = 0;  // max half-width of graph area; set per device in loadResources()
    hidden var propGraphSize as Number = 0;
    hidden var propGraphStyle as Number = 0;
    hidden var propBottomGraphStyle as Number = 0;
    hidden var propGraphXAxisLabels as Boolean = false;
    hidden var propGraphYAxisLabels as Boolean = false;
    hidden var bottomFieldWidths as Array<Number> = [3, 3, 3, 0];

    hidden var fontMoon as WatchUi.FontResource?;
    hidden var fontIcons as WatchUi.FontResource?;
    hidden var fontClock as WatchUi.FontResource?;
    hidden var fontClockOutline as WatchUi.FontResource?;
    hidden var fontLabel as WatchUi.FontResource?;
    hidden var fontTinyData as WatchUi.FontResource?;
    hidden var fontSmallData as WatchUi.FontResource?;
    hidden var fontAODData as WatchUi.FontResource?;
    hidden var fontBottomData as WatchUi.FontResource?;
    hidden var fontBattery as WatchUi.FontResource?;
    hidden var fontBottomCompactData as WatchUi.FontResource?; // Smaller 5-digit bottom font (Round240 large mode)


    // Layout Caching
    hidden var fieldXCoords as Array<Number> = [0, 0, 0, 0];
    hidden var fieldY as Number = 0;
    hidden var bottomFiveY as Number = 0;
    (:Square) hidden var bottomFive1X as Number = 0;
    (:Square) hidden var bottomFive2X as Number = 0;
    (:Square) hidden var dualBottomFieldActive as Boolean = false;
    (:Square) hidden var bottomFiveYOriginal as Number = 0;

    hidden var drawGradient as BitmapResource?;
    hidden var drawAODPattern as BitmapResource?;
    
    public var nightModeOverride as Number = -1;
    hidden var theme as ThemeManager = new ThemeManager();
    hidden var weatherCondition as StoredWeather or Null;
    hidden var propWeatherProvider as Number = 0;
    hidden var wxError as String or Null = null;
    hidden var canBurnIn as Boolean = false;
    hidden var isSleeping as Boolean = false;
    hidden var lastUpdate as Number? = null;
    hidden var lastSlowUpdate as Number? = null;
    hidden var cachedValues as Dictionary = {};
    hidden var cachedTempUnit as String = "C";
    hidden var _cachedClockMin as Number = -1;
    hidden var _cachedClockStr as String = "";
    hidden var _cachedMoonStr as String = "";
    hidden var _activeFieldWidths as Array<Number> = [3, 3, 3, 0];

    hidden var weatherStorage as WeatherStorage = new WeatherStorage();

    hidden var doesPartialUpdate as Boolean = false;
    public var dataHelper as DataHelper = new DataHelper();
    hidden var weatherHelper as WeatherDisplayHelper = new WeatherDisplayHelper();
    hidden var graphRenderer as GraphRenderer = new GraphRenderer();
    hidden var bottomGraphRenderer as GraphRenderer = new GraphRenderer();
    (:Square) hidden var bottomGraphRenderer2 as GraphRenderer = new GraphRenderer();
    public var resolver as ValueResolver = new ValueResolver(weatherHelper, dataHelper);
    
    hidden var propIs24H as Boolean = false;
    hidden var propTheme as Integer = 0;
    hidden var propNightTheme as Integer = -1;
    hidden var propNightThemeActivation as Number = 0;
    hidden var propColorOverride as String = "";
    hidden var propColorOverride2 as String = "";
    hidden var propClockOutlineStyle as Number = 0;
    hidden var propClockGradientOverlay as Number = 0;
    hidden var propClockFont as Number = 0;
    hidden var propFontSize as Number = 0;
    hidden var propBatteryVariant as Number = 3;
    hidden var propShowSeconds as Boolean = true;
    hidden var propFieldLayout as Number = 0;
    hidden var propLeftValueShows as Number = 6;
    hidden var propMiddleValueShows as Number = 10;
    hidden var propRightValueShows as Number = 0;
    hidden var propFourthValueShows as Number = 0;
    hidden var propAlwaysShowSeconds as Boolean = false;
    hidden var propUpdateFreq as Number = 5;
    hidden var propShowClockBg as Boolean = true;
    hidden var propShowDataBg as Boolean = false;
    hidden var propAodStyle as Number = 1;
    hidden var propAodFieldShows as Number = -1;
    hidden var propAodRightFieldShows as Number = -2;
    hidden var propDateFieldShows as Number = -1;
    hidden var propBottomFieldShows as Number = 17;
    hidden var propBottomField2Shows as Number = -2;
    hidden var propAodAlignment as Number = 0;
    hidden var propDateAlignment as Number = 0;
    hidden var propBottomFieldAlignment as Number = 2;
    hidden var propBottomFieldLabelAlignment as Number = 0;
    hidden var propLeftBarShows as Number = 1;
    hidden var propRightBarShows as Number = 2;
    hidden var propSideBarWidth as Number = 0;
    hidden var propLimitBarHeight as Boolean = false;
    hidden var actualBarWidth as Number = 0;
    hidden var maxSideBarHeight as Number = 0;
    hidden var propIcon1 as Number = 1;
    hidden var propIcon2 as Number = 2;
    hidden var propHemisphere as Number = 0;
    hidden var propHourFormat as Number = 0;
    hidden var propZeropadHour as Boolean = true;
    hidden var propTimeSeparator as Number = 0;
    hidden var propTempUnit as Number = 0;
    hidden var propShowTempUnit as Boolean = true;
    hidden var propDistanceUnit as Number = 0;
    hidden var propIsMetricDistance as Boolean = true;
    hidden var propWindUnit as Number = 0;
    hidden var propPrecipAmountUnit as Number = 0;
    hidden var propPressureUnit as Number = 0;
    hidden var propTopPartShows as Number = 0;
    hidden var propGraphData as Number = 0;
    hidden var propSunriseFieldShows as Number = 39;
    hidden var propSunsetFieldShows as Number = 40;
    hidden var propWeatherLine1Shows as Number = 79;
    hidden var propWeatherLine2Shows as Number = 80;
    hidden var propWeatherFormat1 as String = "t w p";
    hidden var propWeatherFormat2 as String = "c";
    hidden var propDateFormat as Number = 0;
    hidden var propDateCustomFormat as String = "DDD, DD MMMM";
    hidden var propNotificationCountShows as Number = 36;
    hidden var propSecondsShows as Number = -3;
    hidden var propTzOffset1 as Number = 0;
    hidden var propTzOffset2 as Number = 0;
    hidden var propTzName1 as String = "";
    hidden var propTzName2 as String = "";
    hidden var propTzHourFormat as Number = 0;
    hidden var propWeekOffset as Number = 0;
    hidden var propLabelVisibility as Number = 0;
    hidden var propSmallFontVariant as Number = 0;
    hidden var propBottomFontVariant as Number = 2;
    hidden var propStressDynamicColor as Boolean = false;

    var clockBgText = "";

    (:Round240) const barWidth = 3;
    (:Round260) const barWidth = 3;
    (:Round280) const barWidth = 3;
    (:Round390) const barWidth = 4;
    (:Round416) const barWidth = 4;
    (:Round454) const barWidth = 4;
    (:Square) const barWidth = 4;

    // === INITIALIZATION & SETTINGS ===

    function initialize() {
        WatchFace.initialize();
        canBurnIn = System.getDeviceSettings().requiresBurnInProtection;
        screenHeight = Toybox.System.getDeviceSettings().screenHeight;
        screenWidth = Toybox.System.getDeviceSettings().screenWidth;
        centerX = Math.round(screenWidth / 2);
        centerY = Math.round(screenHeight / 2);
        marginY = Math.round(screenHeight / 30);
        marginX = Math.round(screenWidth / 20);
        reloadSettings();
    }

    hidden function reloadSettings() as Void {
        updateProperties();
        loadResources();

        if(propTopPartShows == 0) {
            fontMoon = Application.loadResource(Rez.Fonts.moon);
        } else {
            fontMoon = null;
            _cachedMoonStr = "";
        }

        halfMarginY = Math.round(marginY / 2);
        halfClockHeight = Math.round(clockHeight / 2);
        if(clockBgText.length() == 4) {
            halfClockWidth = Math.round((clockWidth / 5 * 4.2) / 2).toNumber();
        } else {
            halfClockWidth = Math.round(clockWidth / 2);
        }

        graphRenderer.configure(
            graphBarWidth, graphBarSpacing, graphTargetWidth, graphHalfWidth, halfMarginY,
            fontLabel, labelHeight, propGraphData, propGraphStyle, propGraphXAxisLabels, propGraphYAxisLabels,
            propFontSize == 1 ? 1 : 0, formatHour(13, propIs24H, propHourFormat) == 13, /* 24h axis */
            propIsMetricDistance, propPressureUnit
        );

        var bottomFieldWidth = bottomDataWidth * 5;
        var bottomGraphTargetWidth = Math.round(bottomFieldWidth / (graphBarWidth + graphBarSpacing));
        var bottomGraphHalfWidth = Math.round(bottomFieldWidth / 2);
        var bottomGraphDataSource = GraphRenderer.isGraphCode(propBottomFieldShows)
            ? GraphRenderer.graphCodeToDataSource(propBottomFieldShows) : 0;
        bottomGraphRenderer.configure(
            graphBarWidth, graphBarSpacing, bottomGraphTargetWidth, bottomGraphHalfWidth, halfMarginY,
            fontLabel, labelHeight, bottomGraphDataSource, propBottomGraphStyle, false, false,
            0, propIs24H, propIsMetricDistance, propPressureUnit
        );
        configureBottomGraphRenderer2(bottomGraphTargetWidth, bottomGraphHalfWidth);

        calculateLayout();
        calculateBarLimits();
        updateActiveLabels();
        updateWeather();
        _cachedClockMin = -1;
    }

    hidden function updateProperties() as Void {
        var p = Application.Properties;
        propTheme = p.getValue("colorTheme") as Number;
        propNightTheme = p.getValue("nightColorTheme") as Number;
        propNightThemeActivation = p.getValue("nightThemeActivation") as Number;
        propColorOverride = p.getValue("colorOverride") as String;
        propColorOverride2 = p.getValue("colorOverride2") as String;
        propClockOutlineStyle = p.getValue("clockOutlineStyle") as Number;
        propClockGradientOverlay = p.getValue("clockGradientOverlay") as Number;
        propClockFont = p.getValue("clockFont") as Number;
        propFontSize = p.getValue("fontSize") as Number;
        propTopPartShows = p.getValue("topPartShows") as Number;
        propGraphData = p.getValue("histogramData") as Number;
        propGraphSize = p.getValue("histogramSize") as Number;
        propGraphStyle = p.getValue("graphStyle") as Number;
        propBottomGraphStyle = p.getValue("bottomGraphStyle") as Number;
        propGraphXAxisLabels = p.getValue("graphXAxisLabels") as Boolean;
        propGraphYAxisLabels = p.getValue("graphYAxisLabels") as Boolean;
        graphRenderer.clearCache();
        bottomGraphRenderer.clearCache();
        propSunriseFieldShows = p.getValue("sunriseFieldShows") as Number;
        propSunsetFieldShows = p.getValue("sunsetFieldShows") as Number;
        propWeatherLine1Shows = p.getValue("weatherLine1Shows") as Number;
        propWeatherLine2Shows = p.getValue("weatherLine2Shows") as Number;
        propWeatherFormat1 = p.getValue("weatherFormat1") as String;
        propWeatherFormat2 = p.getValue("weatherFormat2") as String;
        propDateFieldShows = p.getValue("dateFieldShows") as Number;
        propShowSeconds = p.getValue("showSeconds") as Boolean;
        propAlwaysShowSeconds = p.getValue("alwaysShowSeconds") as Boolean;
        propFieldLayout = p.getValue("fieldLayout") as Number;
        propLeftValueShows = p.getValue("leftValueShows") as Number;
        propMiddleValueShows = p.getValue("middleValueShows") as Number;
        propRightValueShows = p.getValue("rightValueShows") as Number;
        propFourthValueShows = p.getValue("fourthValueShows") as Number;
        propBottomFieldShows = p.getValue("bottomFieldShows") as Number;
        loadBottomField2Property();
        propLeftBarShows = p.getValue("leftBarShows") as Number;
        propRightBarShows = p.getValue("rightBarShows") as Number;
        propSideBarWidth = p.getValue("sideBarWidth") as Number;
        propLimitBarHeight = p.getValue("limitBarHeight") as Boolean;
        propIcon1 = p.getValue("icon1") as Number;
        propIcon2 = p.getValue("icon2") as Number;
        propBatteryVariant = p.getValue("batteryVariant") as Number;

        propUpdateFreq = p.getValue("updateFreq") as Number;
        propShowClockBg = p.getValue("showClockBg") as Boolean;
        propShowDataBg = p.getValue("showDataBg") as Boolean;
        propAodStyle = p.getValue("aodStyle") as Number;
        propAodFieldShows = p.getValue("aodFieldShows") as Number;
        propAodRightFieldShows = p.getValue("aodRightFieldShows") as Number;
        propAodAlignment = p.getValue("aodAlignment") as Number;
        propDateAlignment = p.getValue("dateAlignment") as Number;
        propBottomFieldAlignment = p.getValue("bottomFieldAlignment") as Number;
        propBottomFieldLabelAlignment = p.getValue("bottomFieldLabelAlignment") as Number;
        propHemisphere = p.getValue("hemisphere") as Number;
        propHourFormat = p.getValue("hourFormat") as Number;
        propZeropadHour = p.getValue("zeropadHour") as Boolean;
        propIs24H = System.getDeviceSettings().is24Hour;
        propTimeSeparator = p.getValue("timeSeparator") as Number;
        // propTimeSeparator Auto (4): if 12h time use AM/PM (3), if 24h time use : (4)
        if (propTimeSeparator == 4) {
            if ((!propIs24H and propHourFormat == 0) or propHourFormat == 2) { propTimeSeparator = 3; } else { propTimeSeparator = 0; }
        }
        propTempUnit = p.getValue("tempUnit") as Number;
        propShowTempUnit = p.getValue("showTempUnit") as Boolean;
        propDistanceUnit = p.getValue("distanceUnit") as Number;
        propIsMetricDistance = (System.getDeviceSettings().distanceUnits == System.UNIT_METRIC and propDistanceUnit == 0) or propDistanceUnit == 1;
        propWindUnit = p.getValue("windUnit") as Number;
        propPrecipAmountUnit = p.getValue("precipAmountUnit") as Number;
        propPressureUnit = p.getValue("pressureUnit") as Number;
        propLabelVisibility = p.getValue("labelVisibility") as Number;
        propDateFormat = p.getValue("dateFormat") as Number;
        propDateCustomFormat = p.getValue("dateCustomFormat") as String;
        propNotificationCountShows = p.getValue("notificationCountShows") as Number;
        propSecondsShows = p.getValue("secondsShows") as Number;
        propTzOffset1 = p.getValue("tzOffset1") as Number;
        propTzOffset2 = p.getValue("tzOffset2") as Number;
        propTzName1 = p.getValue("tzName1") as String;
        propTzName2 = p.getValue("tzName2") as String;
        propTzHourFormat = p.getValue("tzHourFormat") as Number;
        propWeekOffset = p.getValue("weekOffset") as Number;
        propSmallFontVariant = p.getValue("smallFontVariant") as Number;
        propBottomFontVariant = p.getValue("bottomFontVariant") as Number;
        propStressDynamicColor = p.getValue("stressDynamicColor") as Boolean;
        propWeatherProvider = p.getValue("weatherProvider") as Number;

        theme.resetNightMode(); // force update color theme
        updateColorTheme();
        resolver.configure(
            propIs24H, propHourFormat, propTzHourFormat,
            propTzOffset1, propTzOffset2, propTzName1, propTzName2,
            propDateFormat, propDateCustomFormat, propWeekOffset,
            propFontSize, propIsMetricDistance, propPressureUnit, propShowTempUnit,
            propWeatherFormat1, propWeatherFormat2,
            propSunriseFieldShows, propSunsetFieldShows,
            propLeftValueShows, propMiddleValueShows, propRightValueShows, propFourthValueShows
        );

        if(propTimeSeparator == 2) {
            clockBgText = "####";
        } else if(propTimeSeparator == 3) {
            clockBgText = "####B";
        } else if(propTimeSeparator == 5) {
            clockBgText = "##!##";
        } else {
            if(propClockFont == 2) {
                clockBgText = "## ##";
            } else {
                clockBgText = "#####";
            }
        }
    }

    hidden function loadFontVariant(resDefault, resReadable, resLines, variant as Number) as FontResource {
        var selectedRes = resLines;
        if (variant == 0) {
            selectedRes = resDefault;
        } else if (variant == 1) {
            selectedRes = resReadable;
        }
        return Application.loadResource(selectedRes) as FontResource;
    }

    hidden function loadAODGraphics() as Void {
        if(propClockGradientOverlay == 0 or propClockGradientOverlay == 2 or propClockGradientOverlay == 4) {
            drawGradient = Application.loadResource(Rez.Drawables.gradient) as BitmapResource;
        } else {
            drawGradient = null;
        }

        if(propAodStyle != 1) {
            drawAODPattern = null;
        } else if(propClockGradientOverlay == 0 or propClockGradientOverlay == 1) {
            drawAODPattern = Application.loadResource(Rez.Drawables.aod) as BitmapResource;
        } else if(propClockGradientOverlay == 4 or propClockGradientOverlay == 5) {
            drawAODPattern = Application.loadResource(Rez.Drawables.aod3) as BitmapResource;
        } else {
            drawAODPattern = Application.loadResource(Rez.Drawables.aod2) as BitmapResource;
        }
    }

    (:Round240)
    hidden function loadResources() as Void {
        switch(propClockFont) {
            case 1:  fontClock = Application.loadResource(Rez.Fonts.segments80narrow_2); break;
            case 2:  fontClock = Application.loadResource(Rez.Fonts.segments80narrow_3); break;
            case 3:  fontClock = Application.loadResource(Rez.Fonts.segments80narrow_4); break;
            case 4:  fontClock = Application.loadResource(Rez.Fonts.segments80narrow_2r); break;
            default: fontClock = Application.loadResource(Rez.Fonts.segments80narrow); break;
        }

        if(propFontSize == 0) {
            // MkII-proven 240x240 sizing, adapted to MkIII font variants.
            fontTinyData = Application.loadResource(Rez.Fonts.smol);
            fontSmallData = loadFontVariant(
                Rez.Fonts.led_small,
                Rez.Fonts.led_small_readable,
                Rez.Fonts.led_small_lines,
                propSmallFontVariant
            );
            // Fixed-width variants: bottom fields are drawn on a fixed grid, so '.' and ':' need a full cell.
            fontBottomData = loadFontVariant(
                Rez.Fonts.led_small_fixed,
                Rez.Fonts.led_small_readable_fixed,
                Rez.Fonts.led_small_lines_fixed,
                propBottomFontVariant
            );
            fontBottomCompactData = null;
            fontLabel = Application.loadResource(Rez.Fonts.xsmol);
            fontBattery = fontTinyData;

            marginY = Math.round(screenHeight / 35);
            labelHeight = 5;
            tinyDataHeight = 8;
            smallDataHeight = 13;
            secondsClipWidth = 24;
            bottomFiveAdj = 0;
            baseY = centerY - smallDataHeight + 4;
            aboveLine2Adjustment = 5;
            bottomFieldWidths = [3, 3, 3, 0];
            largeDataWidth = 12;
            bottomFiveXAdj = -19;
            batteryXAdj = 32;
            bottomIconYAdj = -5;
            batteryStepWidth = 28;
            batteryHiddenYAdj = -10;
        } else {
            // Round240 large mode keeps ancillary rows compact while
            // retaining the larger font for the main bottom data fields.
            fontTinyData = Application.loadResource(Rez.Fonts.storre);
            fontSmallData = loadFontVariant(
                Rez.Fonts.led_small,
                Rez.Fonts.led_small_readable,
                Rez.Fonts.led_small_lines,
                propSmallFontVariant
            );
            fontBottomData = loadFontVariant(
                Rez.Fonts.led,
                Rez.Fonts.led_inbetween,
                Rez.Fonts.led_lines,
                propBottomFontVariant
            );
            fontBottomCompactData = loadFontVariant(
                Rez.Fonts.led_small_fixed,
                Rez.Fonts.led_small_readable_fixed,
                Rez.Fonts.led_small_lines_fixed,
                propBottomFontVariant
            );
            fontLabel = fontTinyData;
            fontBattery = Application.loadResource(Rez.Fonts.led_small_lines);

            marginY = 4;
            labelHeight = 8;
            tinyDataHeight = 8;
            smallDataHeight = 13;
            secondsClipWidth = 24;
            bottomFiveAdj = 5;
            baseY = centerY - 6;
            aboveLine2Adjustment = 3;
            bottomFieldWidths = [4, 4, 0, 0];
            largeDataWidth = 18;
            bottomFiveXAdj = -25;
            batteryXAdj = 29;
            bottomIconYAdj = -5;
            batteryStepWidth = 0;
            batteryHiddenYAdj = 0;
        }

        fontIcons = Application.loadResource(Rez.Fonts.icons);

        clockHeight = 80;
        clockWidth = 220;
        labelMargin = 6;
        largeDataHeight = 20;
        bottomDataWidth = 12;
        bottomFiveStepAdj = 30;
        batteryYAdj = -3;

        baseX = centerX;
        fieldSpaceingAdj = 10;
        barBottomAdj = 1;

        graphBarWidth = (propGraphSize == 1) ? 2 : 1;
        graphBarSpacing = (propGraphSize == 1) ? 2 : 1;
        graphHeight = (propGraphSize == 1) ? 22 : 15;
        graphTargetWidth = (propGraphSize == 1) ? 20 : 30;
        graphHalfWidth = screenWidth / 6;
    }

    (:Round260)
    hidden function loadResources() as Void {
        switch(propClockFont) {
            case 1:  fontClock = Application.loadResource(Rez.Fonts.segments80_2); break;
            case 2:  fontClock = Application.loadResource(Rez.Fonts.segments80_3); break;
            case 3:  fontClock = Application.loadResource(Rez.Fonts.segments80_4); break;
            case 4:  fontClock = Application.loadResource(Rez.Fonts.segments80_2r); break;
            default: fontClock = Application.loadResource(Rez.Fonts.segments80); break;
        }

        if(propFontSize == 0) {
            fontTinyData = Application.loadResource(Rez.Fonts.storre);
            fontSmallData = loadFontVariant(Rez.Fonts.led_small, Rez.Fonts.led_small_readable, Rez.Fonts.led_small_lines, propSmallFontVariant);
            fontBottomData = loadFontVariant(Rez.Fonts.led, Rez.Fonts.led_inbetween, Rez.Fonts.led_lines, propBottomFontVariant);
            fontLabel = Application.loadResource(Rez.Fonts.smol);
            fontBattery = fontLabel;

            marginY = 5;
            labelHeight = 8;
            tinyDataHeight = 10;
            smallDataHeight = 13;
            secondsClipWidth = 24;
            bottomFiveAdj = 2;
            baseY = centerY - smallDataHeight;
            aboveLine2Adjustment = 5;
            bottomFieldWidths = [3, 3, 3, 0];
        } else {
            fontTinyData = Application.loadResource(Rez.Fonts.storre);
            fontSmallData = loadFontVariant(Rez.Fonts.led, Rez.Fonts.led_inbetween, Rez.Fonts.led_lines, propSmallFontVariant);
            fontBottomData = loadFontVariant(Rez.Fonts.led, Rez.Fonts.led_inbetween, Rez.Fonts.led_lines, propBottomFontVariant);
            fontLabel = fontTinyData;
            fontBattery = Application.loadResource(Rez.Fonts.led_small_lines);

            marginY = 4;
            labelHeight = 10;
            tinyDataHeight = 10;
            smallDataHeight = 20;
            secondsClipWidth = 36;
            bottomFiveAdj = 2;
            baseY = centerY - 6;
            aboveLine2Adjustment = 3;
            bottomFieldWidths = [4, 4, 0, 0];
        }

        fontIcons = Application.loadResource(Rez.Fonts.icons);
        clockHeight = 80;
        clockWidth = 230;
        labelMargin = 6;
        largeDataHeight = 20;
        largeDataWidth = 18;
        bottomDataWidth = 18;

        baseX = centerX + 1;
        fieldSpaceingAdj = 5;
        barBottomAdj = 1;
        graphBarWidth = (propGraphSize == 1) ? 2 : 1;
        graphBarSpacing = (propGraphSize == 1) ? 2 : 1;
        graphHeight = (propGraphSize == 1) ? 25 : 18;
        graphTargetWidth = (propGraphSize == 1) ? 20 : 40;
        graphHalfWidth = screenWidth / 6;
    }

    (:Round280)
    hidden function loadResources() as Void {
        switch(propClockFont) {
            case 1:  fontClock = Application.loadResource(Rez.Fonts.segments80wide_2); break;
            case 2:  fontClock = Application.loadResource(Rez.Fonts.segments80wide_3); break;
            case 3:  fontClock = Application.loadResource(Rez.Fonts.segments80wide_4); break;
            case 4:  fontClock = Application.loadResource(Rez.Fonts.segments80wide_2r); break;
            default: fontClock = Application.loadResource(Rez.Fonts.segments80wide); break;
        }
        if(propFontSize == 0) {
            fontTinyData = Application.loadResource(Rez.Fonts.storre);
            fontSmallData = loadFontVariant(Rez.Fonts.led_small, Rez.Fonts.led_small_readable, Rez.Fonts.led_small_lines, propSmallFontVariant);
            fontBottomData = loadFontVariant(Rez.Fonts.led, Rez.Fonts.led_inbetween, Rez.Fonts.led_lines, propBottomFontVariant);
            fontLabel = Application.loadResource(Rez.Fonts.smol);
            fontBattery = fontLabel;

            marginY = 8;
            labelHeight = 8;
            smallDataHeight = 13;
            secondsClipWidth = 24;
            bottomFiveAdj = 5;
            baseY = centerY - smallDataHeight - 4;
            aboveLine2Adjustment = 2;
            bottomFieldWidths = [4, 3, 4, 0];
        } else {
            fontTinyData = Application.loadResource(Rez.Fonts.storre);
            fontSmallData = loadFontVariant(Rez.Fonts.led, Rez.Fonts.led_inbetween, Rez.Fonts.led_lines, propSmallFontVariant);
            fontBottomData = loadFontVariant(Rez.Fonts.led, Rez.Fonts.led_inbetween, Rez.Fonts.led_lines, propBottomFontVariant);
            fontLabel = fontTinyData;
            fontBattery = Application.loadResource(Rez.Fonts.led_small_lines);

            marginY = 6;
            labelHeight = 10;
            smallDataHeight = 20;
            secondsClipWidth = 36;
            bottomFiveAdj = 5;
            baseY = centerY - 5;
            aboveLine2Adjustment = 2;
            bottomFieldWidths = [3, 3, 3, 0];
        }

        fontIcons = Application.loadResource(Rez.Fonts.icons);
        clockHeight = 80;
        clockWidth = 240;
        labelMargin = 6;
        tinyDataHeight = 10;
        largeDataHeight = 20;
        largeDataWidth = 18;
        bottomDataWidth = 18;
        baseX = centerX;
        barBottomAdj = 1;
        graphBarWidth = (propGraphSize == 1) ? 2 : 1;
        graphBarSpacing = (propGraphSize == 1) ? 2 : 1;
        graphHeight = (propGraphSize == 1) ? 28 : 20;
        graphTargetWidth = (propGraphSize == 1) ? 20 : 40;
        graphHalfWidth = screenWidth / 6;
    }

    (:Round390)
    hidden function loadResources() as Void {
        var outlineRes = Rez.Fonts.segments125outline;
        switch(propClockFont) {
            case 1:  fontClock = Application.loadResource(Rez.Fonts.segments125_2); outlineRes = Rez.Fonts.segments125outline_2; break;
            case 2:  fontClock = Application.loadResource(Rez.Fonts.segments125_3); outlineRes = Rez.Fonts.segments125outline_3; break;
            case 3:  fontClock = Application.loadResource(Rez.Fonts.segments125_4); outlineRes = Rez.Fonts.segments125outline_4; break;
            case 4:  fontClock = Application.loadResource(Rez.Fonts.segments125_2r); outlineRes = Rez.Fonts.segments125outline_2r; break;
            default: fontClock = Application.loadResource(Rez.Fonts.segments125); break;
        }
        fontClockOutline = (propClockOutlineStyle != 0 and propClockOutlineStyle != 4) ? Application.loadResource(outlineRes) : null;

        if(propFontSize == 0) {
            fontTinyData = Application.loadResource(Rez.Fonts.led_small_lines);
            fontSmallData = loadFontVariant(Rez.Fonts.led, Rez.Fonts.led_inbetween, Rez.Fonts.led_lines, propSmallFontVariant);
            fontBottomData = loadFontVariant(Rez.Fonts.led_big, Rez.Fonts.led_big_readable, Rez.Fonts.led_big_lines, propBottomFontVariant);
            fontLabel = Application.loadResource(Rez.Fonts.storre);
            fontAODData = Application.loadResource(Rez.Fonts.led);
            fontBattery = fontTinyData;

            clockWidth = 360;
            textSideAdj = 2;
            marginY = 10;
            labelHeight = 10;
            smallDataHeight = 20;
            bottomFiveAdj = 6;
            baseY = centerY - smallDataHeight - 3;
            bottomFieldWidths = [4, 3, 4, 0];
        } else {
            fontTinyData = Application.loadResource(Rez.Fonts.led_small_lines);
            fontSmallData = loadFontVariant(Rez.Fonts.led_big, Rez.Fonts.led_big_readable, Rez.Fonts.led_big_lines, propSmallFontVariant);
            fontBottomData = loadFontVariant(Rez.Fonts.led_big, Rez.Fonts.led_big_readable, Rez.Fonts.led_big_lines, propBottomFontVariant);
            fontLabel = fontTinyData;
            fontAODData = Application.loadResource(Rez.Fonts.led_big);
            fontBattery = Application.loadResource(Rez.Fonts.led_lines);

            clockWidth = 360 - 4;
            textSideAdj = 10;
            marginY = 8;
            labelHeight = 13;
            smallDataHeight = 27;
            bottomFiveAdj = 4;
            baseY = centerY - 6;
            bottomFieldWidths = [3, 3, 3, 0];
        }

        loadAODGraphics();

        fontIcons = Application.loadResource(Rez.Fonts.icons_large);
        clockHeight = 125;
        labelMargin = 8;
        tinyDataHeight = 13;
        largeDataHeight = 27;
        largeDataWidth = 24;
        bottomDataWidth = 24;
        baseX = centerX;
        barBottomAdj = 2;
        graphHeight = (propGraphSize == 1) ? 35 : 25;
        graphHalfWidth = screenWidth / 7;
        graphTargetWidth = 30;
    }

    (:Round416)
    hidden function loadResources() as Void {
        var outlineRes = Rez.Fonts.segments125outline;
        switch(propClockFont) {
            case 1:  fontClock = Application.loadResource(Rez.Fonts.segments125_2); outlineRes = Rez.Fonts.segments125outline_2; break;
            case 2:  fontClock = Application.loadResource(Rez.Fonts.segments125_3); outlineRes = Rez.Fonts.segments125outline_3; break;
            case 3:  fontClock = Application.loadResource(Rez.Fonts.segments125_4); outlineRes = Rez.Fonts.segments125outline_4; break;
            case 4:  fontClock = Application.loadResource(Rez.Fonts.segments125_2r); outlineRes = Rez.Fonts.segments125outline_2r; break;
            default: fontClock = Application.loadResource(Rez.Fonts.segments125); break;
        }
        fontClockOutline = (propClockOutlineStyle != 0 and propClockOutlineStyle != 4) ? Application.loadResource(outlineRes) : null;

        if(propFontSize == 0) {
            fontTinyData = Application.loadResource(Rez.Fonts.led_small_lines);
            fontSmallData = loadFontVariant(Rez.Fonts.led, Rez.Fonts.led_inbetween, Rez.Fonts.led_lines, propSmallFontVariant);
            fontBottomData = loadFontVariant(Rez.Fonts.led_big, Rez.Fonts.led_big_readable, Rez.Fonts.led_big_lines, propBottomFontVariant);
            fontLabel = Application.loadResource(Rez.Fonts.storre);
            fontAODData = Application.loadResource(Rez.Fonts.led);
            fontBattery = fontTinyData;

            textSideAdj = 4;
            marginY = 13;
            labelHeight = 10;
            smallDataHeight = 20;
            baseY = centerY - smallDataHeight - 4;
            bottomFieldWidths = [4, 4, 4, 0];
        } else {
            fontTinyData = Application.loadResource(Rez.Fonts.led_small_lines);
            fontSmallData = loadFontVariant(Rez.Fonts.led_big, Rez.Fonts.led_big_readable, Rez.Fonts.led_big_lines, propSmallFontVariant);
            fontBottomData = loadFontVariant(Rez.Fonts.led_big, Rez.Fonts.led_big_readable, Rez.Fonts.led_big_lines, propBottomFontVariant);
            fontLabel = fontTinyData;
            fontAODData = Application.loadResource(Rez.Fonts.led_big);
            fontBattery = Application.loadResource(Rez.Fonts.led_lines);

            textSideAdj = 2;
            marginY = 12;
            labelHeight = 13;
            smallDataHeight = 27;
            baseY = centerY - 5;
            bottomFieldWidths = [4, 3, 4, 0];
        }

        loadAODGraphics();

        fontIcons = Application.loadResource(Rez.Fonts.icons_large);
        clockHeight = 125;
        clockWidth = 360;
        labelMargin = 8;
        tinyDataHeight = 13;
        largeDataHeight = 27;
        largeDataWidth = 24;
        bottomDataWidth = 24;
        baseX = centerX;
        barBottomAdj = 2;
        //bottomFiveAdj = 8;
        graphHeight = (propGraphSize == 1) ? 35 : 25;
        graphTargetWidth = 32;
        graphHalfWidth = screenWidth / 7;
    }

    (:Round454)
    hidden function loadResources() as Void {
        var outlineRes = Rez.Fonts.segments145outline;
        switch(propClockFont) {
            case 1:  fontClock = Application.loadResource(Rez.Fonts.segments145_2); outlineRes = Rez.Fonts.segments145outline_2; break;
            case 2:  fontClock = Application.loadResource(Rez.Fonts.segments145_3); outlineRes = Rez.Fonts.segments145outline_3; break;
            case 3:  fontClock = Application.loadResource(Rez.Fonts.segments145_4); outlineRes = Rez.Fonts.segments145outline_4; break;
            case 4:  fontClock = Application.loadResource(Rez.Fonts.segments145_2r); outlineRes = Rez.Fonts.segments145outline_2r; break;
            default: fontClock = Application.loadResource(Rez.Fonts.segments145); break;
        }
        fontClockOutline = (propClockOutlineStyle != 0 and propClockOutlineStyle != 4) ? Application.loadResource(outlineRes) : null;

        if(propFontSize == 0) {
            fontTinyData = Application.loadResource(Rez.Fonts.led_small_lines);
            fontSmallData = loadFontVariant(Rez.Fonts.led, Rez.Fonts.led_inbetween, Rez.Fonts.led_lines, propSmallFontVariant);
            fontBottomData = loadFontVariant(Rez.Fonts.led_big, Rez.Fonts.led_big_readable, Rez.Fonts.led_big_lines, propBottomFontVariant);
            fontLabel = Application.loadResource(Rez.Fonts.storre);
            fontAODData = Application.loadResource(Rez.Fonts.led);
            fontBattery = fontTinyData;

            textSideAdj = 1;
            marginY = 15;
            labelHeight = 10;
            smallDataHeight = 20;
            bottomFiveAdj = 8;
            baseY = centerY - smallDataHeight;
            bottomFieldWidths = [4, 4, 4, 0];

        } else {
            fontTinyData = Application.loadResource(Rez.Fonts.led_small_lines);
            fontSmallData = loadFontVariant(Rez.Fonts.led_big, Rez.Fonts.led_big_readable, Rez.Fonts.led_big_lines, propSmallFontVariant);
            fontBottomData = loadFontVariant(Rez.Fonts.led_big, Rez.Fonts.led_big_readable, Rez.Fonts.led_big_lines, propBottomFontVariant);
            fontLabel = fontTinyData;
            fontAODData = Application.loadResource(Rez.Fonts.led_big);
            fontBattery = Application.loadResource(Rez.Fonts.led_lines);

            textSideAdj = 6;
            marginY = 14;
            labelHeight = 13;
            smallDataHeight = 27;
            bottomFiveAdj = 6;
            baseY = centerY - 5;
            bottomFieldWidths = [3, 3, 3, 0];
        }

        clockHeight = 145;
        clockWidth = 415;
        loadAODGraphics();

        fontIcons = Application.loadResource(Rez.Fonts.icons_large);
        labelMargin = 8;
        tinyDataHeight = 13;
        largeDataHeight = 27;
        baseX = centerX + 3;
        fieldSpaceingAdj = 20;
        largeDataWidth = 24;
        bottomDataWidth = 24;
        barBottomAdj = 2;
        graphHeight = (propGraphSize == 1) ? 40 : 30;
        graphTargetWidth = 38;
        graphHalfWidth = screenWidth / 6;
    }

    (:Square)
    hidden function loadResources() as Void {
        var outlineRes = Rez.Fonts.segments145outline;
        switch(propClockFont) {
            case 1:  fontClock = Application.loadResource(Rez.Fonts.segments145_2); outlineRes = Rez.Fonts.segments145outline_2; break;
            case 2:  fontClock = Application.loadResource(Rez.Fonts.segments145_3); outlineRes = Rez.Fonts.segments145outline_3; break;
            case 3:  fontClock = Application.loadResource(Rez.Fonts.segments145_4); outlineRes = Rez.Fonts.segments145outline_4; break;
            case 4:  fontClock = Application.loadResource(Rez.Fonts.segments145_2r); outlineRes = Rez.Fonts.segments145outline_2r; break;
            default: fontClock = Application.loadResource(Rez.Fonts.segments145); break;
        }
        fontClockOutline = (propClockOutlineStyle != 0 and propClockOutlineStyle != 4) ? Application.loadResource(outlineRes) : null;

        if(propFontSize == 0) {
            fontTinyData = Application.loadResource(Rez.Fonts.led_small_lines);
            fontSmallData = loadFontVariant(Rez.Fonts.led, Rez.Fonts.led_inbetween, Rez.Fonts.led_lines, propSmallFontVariant);
            fontBottomData = loadFontVariant(Rez.Fonts.led_big, Rez.Fonts.led_big_readable, Rez.Fonts.led_big_lines, propBottomFontVariant);
            fontLabel = Application.loadResource(Rez.Fonts.storre);
            fontAODData = Application.loadResource(Rez.Fonts.led);
            fontBattery = fontTinyData;

            textSideAdj = 1;
            marginY = 18;
            labelHeight = 10;
            smallDataHeight = 20;
            bottomFiveAdj = 8;
            baseY = centerY - smallDataHeight - 10;
            bottomFieldWidths = [4, 4, 4, 0];

        } else {
            fontTinyData = Application.loadResource(Rez.Fonts.led_small_lines);
            fontSmallData = loadFontVariant(Rez.Fonts.led_big, Rez.Fonts.led_big_readable, Rez.Fonts.led_big_lines, propSmallFontVariant);
            fontBottomData = loadFontVariant(Rez.Fonts.led_big, Rez.Fonts.led_big_readable, Rez.Fonts.led_big_lines, propBottomFontVariant);
            fontLabel = fontTinyData;
            fontAODData = Application.loadResource(Rez.Fonts.led_big);
            fontBattery = Application.loadResource(Rez.Fonts.led_lines);

            textSideAdj = 6;
            marginY = 14;
            labelHeight = 13;
            smallDataHeight = 27;
            bottomFiveAdj = 6;
            baseY = centerY - 35;
            bottomFieldWidths = [4, 4, 4, 0];
        }
        
        clockHeight = 145;
        clockWidth = 415;
        loadAODGraphics();

        fontIcons = Application.loadResource(Rez.Fonts.icons_large);
        labelMargin = 8;
        tinyDataHeight = 13;
        largeDataHeight = 27;
        baseX = centerX + 3;
        fieldSpaceingAdj = 20;
        largeDataWidth = 24;
        bottomDataWidth = 24;
        barBottomAdj = 2;
        graphBarWidth = 2;
        graphBarSpacing = 2;
        graphHeight = (propGraphSize == 1) ? 40 : 30;
        graphTargetWidth = 45;
        graphHalfWidth = screenWidth / 4;
    }

    hidden function updateActiveLabels() as Void {
        resolver.updateActiveLabels(_activeFieldWidths);
    }

    // === LAYOUT ===

    hidden function calculateLayout() as Void {
        _activeFieldWidths = getFieldWidths();
        var y1 = baseY + halfClockHeight + marginY;
        var y2 = y1 + smallDataHeight + marginY;
        var y3 = y2 + labelHeight + labelMargin + largeDataHeight;
        
        fieldY = y2;
        
        var data_width = Math.sqrt(centerY*centerY - (y3 - centerY)*(y3 - centerY)) * 2 + fieldSpaceingAdj;
        var left_edge = Math.round((screenWidth - data_width) / 2);
        
        // Compute each field center in a single expression to avoid accumulated rounding errors.
        // This keeps symmetric layouts (e.g. 3-5-3) perfectly centered relative to data_width.
        var digits = _activeFieldWidths;
        var tot_digits = digits[0] + digits[1] + digits[2] + digits[3];
        if (tot_digits != 0) {
            var d0 = digits[0].toFloat();
            var d1 = digits[1].toFloat();
            var d2 = digits[2].toFloat();
            var d3 = digits[3].toFloat();
            var tot = tot_digits.toFloat();

            fieldXCoords[0] = left_edge + Math.round((d0 / 2.0) * data_width / tot).toNumber();
            fieldXCoords[1] = left_edge + Math.round((d0 + d1 / 2.0) * data_width / tot).toNumber();
            fieldXCoords[2] = left_edge + Math.round((d0 + d1 + d2 / 2.0) * data_width / tot).toNumber();
            fieldXCoords[3] = left_edge + Math.round((d0 + d1 + d2 + d3 / 2.0) * data_width / tot).toNumber();
        }

        bottomFiveY = y3 + halfMarginY + bottomFiveAdj;
        if((propLabelVisibility == 1 or propLabelVisibility == 3)) { bottomFiveY = bottomFiveY - labelHeight; }
        calculateSquareLayout();
    }

    hidden function calculateBarLimits() as Void {
        actualBarWidth = barWidth * (propSideBarWidth == 1 ? 2 : 1);

        if (!propLimitBarHeight || screenWidth != screenHeight) {
            maxSideBarHeight = clockHeight;
            return;
        }

        var r = screenWidth / 2.0;
        // Distance from screen centre to the bar's outer edge.
        // The gap between clock face and bar is always barWidth; the bar itself is actualBarWidth wide.
        var dx = halfClockWidth + barWidth + actualBarWidth;
        if (dx >= r) {
            maxSideBarHeight = 0;
            return;
        }

        var maxHalfHeight = Math.sqrt(r * r - dx * dx);
        var barBottom = baseY + halfClockHeight + barBottomAdj;
        var maxHeight = barBottom - (centerY - maxHalfHeight);
        maxSideBarHeight = maxHeight < 0 ? 0 : maxHeight.toNumber();
        if (maxSideBarHeight > clockHeight) { maxSideBarHeight = clockHeight; }
    }

    (:Square)
    hidden function calculateSquareLayout() as Void {
        dualBottomFieldActive = (propBottomFieldShows != -2 and propBottomField2Shows != -2);
        bottomFiveYOriginal = bottomFiveY;

        if (dualBottomFieldActive) {
            // Position two 5-digit fields with 40px gap between them, centered
            var fieldWidth = bottomDataWidth * 5;
            var gap = 20;

            bottomFive1X = centerX - (gap / 2) - (fieldWidth / 2);
            bottomFive2X = centerX + (gap / 2) + (fieldWidth / 2);

            // Shift the entire row DOWN to make room for labels above (only if labels visible
            // and at least one field is a non-graph field — graph fields have no labels)
            if ((propLabelVisibility == 0 or propLabelVisibility == 2)
                and (!GraphRenderer.isGraphCode(propBottomFieldShows) or !GraphRenderer.isGraphCode(propBottomField2Shows))) {
                bottomFiveY = bottomFiveY + labelHeight + labelMargin;
            }
        } else {
            // Single field mode - center position
            bottomFive1X = centerX;
            bottomFive2X = centerX;
        }
    }

    (:Round)
    hidden function calculateSquareLayout() as Void {
        // No-op for non-square devices
    }

    // === LIFECYCLE CALLBACKS ===

    // Load your resources here
    function onLayout(dc as Dc) as Void {
    }

    // Called when this View is brought to the foreground.
    // Restore the state of this View and prepare it to be shown.
    // This includes loading resources into memory.
    function onShow() as Void {
        visible = true;
        lastUpdate = null;
        lastSlowUpdate = null;
    }

    // Called when this View is removed from the screen.
    // Save the state of this View here.
    // This includes freeing resources from memory.
    function onHide() as Void {
        visible = false;
    }

    // The user has just looked at their watch. Timers and animations may be started here.
    function onExitSleep() as Void {
        lastUpdate = null;
        lastSlowUpdate = null;
        isSleeping = false;
        WatchUi.requestUpdate();
    }

    // Terminate any active timers and prepare for slow updates.
    function onEnterSleep() as Void {
        lastUpdate = null;
        lastSlowUpdate = null;
        isSleeping = true;
        WatchUi.requestUpdate();
    }

    function onSettingsChanged() as Void {
        weatherStorage.invalidate();
        reloadSettings();
        lastUpdate = null;
        lastSlowUpdate = null;
        WatchUi.requestUpdate();
    }

    public function forceDataRefresh() as Void {
        lastUpdate = null;
    }

    // === UPDATE ENTRY POINTS ===

    // Update the view
    function onUpdate(dc as Dc) as Void {
        if(!visible) { return; }

        var nowMoment = Time.now();
        var unix_timestamp = nowMoment.value();
        var now = Time.Gregorian.info(nowMoment, Time.FORMAT_SHORT);
        if(doesPartialUpdate) {
            dc.clearClip();
            doesPartialUpdate = false;
        }

        if(lastSlowUpdate == null or unix_timestamp - lastSlowUpdate >= 60) {
            lastSlowUpdate = unix_timestamp;
            updateColorTheme();
            updateWeather();
            dataHelper.updateVo2History();
            _cachedMoonStr = (propTopPartShows == 0) ? moonPhase(nowMoment, propHemisphere) : "";
        }

        if(lastUpdate == null or unix_timestamp - lastUpdate >= propUpdateFreq) {
            lastUpdate = unix_timestamp;
            cachedValues = computeDisplayValues(now, nowMoment);
        } else {
            // Only update time-sensitive values
            cachedValues[:dataClock] = getClockData(now);
            if(propShowSeconds) {
                cachedValues[:dataSeconds] = getValueForSeconds(now);
            }
        }

        if(isSleeping and canBurnIn) {
            drawAOD(dc, now, cachedValues);
        } else {
            drawWatchface(dc, now, false, cachedValues, false);
        }
    }

    function onPartialUpdate(dc) {
        if(canBurnIn) { return; }
        if(!propAlwaysShowSeconds or propSecondsShows != -3) { return; } // the field may show something else
        doesPartialUpdate = true;

        // Runs every second against a tight power budget: getClockTime() is far cheaper
        // than building a Gregorian date just to read the seconds.
        var seconds = System.getClockTime().sec.format("%02d");
        var right = baseX + halfClockWidth - textSideAdj;
        var y1 = baseY + halfClockHeight + marginY;

        dc.setClip(right - secondsClipWidth, y1, secondsClipWidth, smallDataHeight + 1);
        dc.setColor(theme.colors[bg], theme.colors[bg]);
        dc.clear();
        dc.setColor(theme.colors[date], Graphics.COLOR_TRANSPARENT);
        dc.drawText(right, y1, fontSmallData, seconds, Graphics.TEXT_JUSTIFY_RIGHT);
    }

    // === UPDATE VALUES ===

    hidden function computeDisplayValues(now as Gregorian.Info, nowMoment as Time.Moment) as Dictionary {
        var values = {} as Dictionary;
        
        values[:dataClock] = getClockData(now);
        resolver.setWeatherData(weatherCondition, cachedTempUnit, nowMoment, now);
        if(isSleeping and canBurnIn and propAodStyle != 2) {
            if(propAodStyle == 1) {
                values[:dataAODLeft] = resolver.getValueByType(propAodFieldShows, 10);
                values[:dataAODRight] = resolver.getValueByType(propAodRightFieldShows, 5);
            }
            return values;
        }

        values[:dataMoon] = _cachedMoonStr;
        var currentMinute = now.hour * 60 + now.min;
        if(propTopPartShows == 2) {
            values[:dataGraph1] = graphRenderer.getCachedDataArray(propGraphData, currentMinute);
            values[:dataGraph1b] = (propGraphData == 10) ? graphRenderer.cachedGraphData2 : null;
        } else {
            values[:dataGraph1] = null;
        }

        // Bottom mini graph data (if bottomFieldShows is a graph code)
        if(GraphRenderer.isGraphCode(propBottomFieldShows)) {
            var ds = GraphRenderer.graphCodeToDataSource(propBottomFieldShows);
            values[:dataBottomGraph] = bottomGraphRenderer.getCachedDataArray(ds, currentMinute);
            values[:dataBottomGraph2b] = (ds == 10) ? bottomGraphRenderer.cachedGraphData2 : null;
            values[:dataBottom] = "";
        } else {
            values[:dataBottomGraph] = null;
        }

        values[:dataLabelTopLeft] = resolver.strLabelTopLeft;
        values[:dataLabelTopRight] = resolver.strLabelTopRight;
        values[:dataLabelBottomLeft] = resolver.strLabelBottomLeft;
        values[:dataLabelBottomMiddle] = resolver.strLabelBottomMiddle;
        values[:dataLabelBottomRight] = resolver.strLabelBottomRight;
        values[:dataLabelBottomFourth] = resolver.strLabelBottomFourth;

        var fieldWidths = _activeFieldWidths;
        if(propTopPartShows != 2) {
            values[:dataTopLeft] = resolver.getValueByType(propSunriseFieldShows, 5);
            values[:dataTopRight] = resolver.getValueByType(propSunsetFieldShows, 5);
        }
        values[:dataAboveLine1] = resolver.getValueByTypeWithUnit(propWeatherLine1Shows, 10);
        values[:dataAboveLine2] = resolver.getValueByTypeWithUnit(propWeatherLine2Shows, 10);
        values[:dataBelow] = resolver.getValueByTypeWithUnit(propDateFieldShows, 10);
        values[:dataNotifications] = resolver.getValueByType(propNotificationCountShows, 2);
        values[:dataBottomLeft] = resolver.getValueByType(propLeftValueShows, fieldWidths[0]);
        values[:dataBottomMiddle] = resolver.getValueByType(propMiddleValueShows, fieldWidths[1]);
        values[:dataBottomRight] = resolver.getValueByType(propRightValueShows, fieldWidths[2]);
        values[:dataBottomFourth] = resolver.getValueByType(propFourthValueShows, fieldWidths[3]);
        if(!GraphRenderer.isGraphCode(propBottomFieldShows)) {
            values[:dataBottom] = resolver.getValueByType(propBottomFieldShows, 5);
        }
        computeBottomField2Values(values, currentMinute);
        var devSettings = System.getDeviceSettings();
        values[:dataIcon1] = dataHelper.getIconState(propIcon1, devSettings);
        values[:dataIcon2] = dataHelper.getIconState(propIcon2, devSettings);
        values[:dataIcon1Count] = dataHelper.getIconCountOverlay(propIcon1, devSettings);
        values[:dataIcon2Count] = dataHelper.getIconCountOverlay(propIcon2, devSettings);
        values[:dataIcon1Color] = dataHelper.getIconColor(propIcon1);
        values[:dataIcon2Color] = dataHelper.getIconColor(propIcon2);
        values[:dataBattery] = dataHelper.getBattData(propBatteryVariant, screenHeight, propFontSize);
        values[:dataLowBattery] = dataHelper.lastLowBattery;
        values[:dataLeftBar] = dataHelper.getBarData(propLeftBarShows);
        values[:dataRightBar] = dataHelper.getBarData(propRightBarShows);

        if(resolver.infoMessage.length() != 0) {
            values[:dataBelow] = resolver.infoMessage;
            resolver.infoMessage = ""; 
        }
        
        values[:dataSeconds] = propShowSeconds ? getValueForSeconds(now) : "";
        
        return values;
    }

    hidden function getClockData(now as Gregorian.Info) as String {
        var key = now.hour * 60 + now.min;
        if(key == _cachedClockMin) { return _cachedClockStr; }
        _cachedClockMin = key;
        var separator = ":";
        var after = "";
        if(propTimeSeparator == 1) { separator = " "; }
        else if(propTimeSeparator == 2) { separator = ""; }
        else if(propTimeSeparator == 3) {
            separator = ""; 
            if(now.hour >= 12) { after = "P"; } else { after = "A"; }
        }
        else if(propTimeSeparator == 5) { separator = ";"; }

        var h = formatHour(now.hour, propIs24H, propHourFormat);
        _cachedClockStr = h.format(propZeropadHour ? "%02d" : "%2d") + separator + now.min.format("%02d") + after;
        return _cachedClockStr;
    }

    hidden function getValueForSeconds(now as Gregorian.Info) as String {
        if(propSecondsShows == -3) {
            // updateSeconds logic
            if(isSleeping and (!propAlwaysShowSeconds or canBurnIn)) {
                return "";
            } else {
                return now.sec.format("%02d");
            }
        }
        return resolver.getValueByType(propSecondsShows, 5);
    }

    (:Square)
    hidden function computeBottomField2Values(values as Dictionary, currentMinute as Number) as Void {
        if(GraphRenderer.isGraphCode(propBottomField2Shows)) {
            var ds = GraphRenderer.graphCodeToDataSource(propBottomField2Shows);
            values[:dataBottom2Graph] = bottomGraphRenderer2.getCachedDataArray(ds, currentMinute);
            values[:dataBottom2Graph2b] = (ds == 10) ? bottomGraphRenderer2.cachedGraphData2 : null;
            values[:dataBottom2] = "";
        } else {
            values[:dataBottom2] = resolver.getValueByType(propBottomField2Shows, 5);
        }
        if (propBottomFieldShows != -2 and propBottomField2Shows != -2) {
            if(!GraphRenderer.isGraphCode(propBottomFieldShows)) {
                values[:dataLabelBottom] = resolver.getLabelByType(propBottomFieldShows, 2);
            }
            if(!GraphRenderer.isGraphCode(propBottomField2Shows)) {
                values[:dataLabelBottom2] = resolver.getLabelByType(propBottomField2Shows, 2);
            }
        }
    }

    (:Round)
    hidden function computeBottomField2Values(values as Dictionary, currentMinute as Number) as Void {
        // No-op for non-square devices devices
    }

    hidden function getFieldWidths() as Array<Number> {
        if(propFieldLayout == 0) { // Auto
            return bottomFieldWidths;
        }
        var packed = [
            3330, 3430, 3340, 4330, 4340, 3440, 4430, 4440,
            3333, 3334, 4333, 4400, 5330, 5000, 5500, 3530
        ][(propFieldLayout >= 1 and propFieldLayout <= 15) ? (propFieldLayout - 1) : 15];
        return [packed / 1000, (packed / 100) % 10, (packed / 10) % 10, packed % 10];
    }

    hidden function updateColorTheme() {
        theme.update(nightModeOverride, propTheme, propNightTheme, propNightThemeActivation, propColorOverride, propColorOverride2, weatherCondition);
        if(theme.infoMessage.length() > 0) {
            resolver.infoMessage = theme.infoMessage;
            theme.infoMessage = "";
        }
    }

    hidden function updateWeather() as Void {
        if (propWeatherProvider == 1 || propWeatherProvider == 2) {
            // Background service handles fetching; view only reads from Application.Storage.
            wxError = Application.Storage.getValue("wx_error") as String?;
            try { weatherCondition = weatherStorage.read(); } catch(e) {}
        } else {
            // Garmin provider: original behavior unchanged.
            wxError = null;
            try { weatherStorage.store(); } catch(e) {} // does nothing without current conditions
            try { weatherCondition = weatherStorage.read(); } catch(e) {}
        }
        cachedTempUnit = weatherHelper.getTempUnit(propTempUnit);
        graphRenderer.tempUnit = cachedTempUnit;
        weatherHelper.update(weatherCondition, wxError, cachedTempUnit, propShowTempUnit, propWindUnit, propPrecipAmountUnit, propIs24H, propHourFormat);
    }

    // === DRAW CHAIN ===

    hidden function drawWatchface(dc as Dc, now as Gregorian.Info, aod as Boolean, values as Dictionary, skipClear as Boolean) as Void {
        // Clear
        dc.setColor(theme.colors[bg], theme.colors[bg]);
        if(!skipClear) { dc.clear(); }
        var yn1 = baseY - halfClockHeight - marginY - smallDataHeight;
        var yn2 = yn1 - marginY - smallDataHeight;
        var yn3 = yn2 - marginY - labelHeight - tinyDataHeight - halfMarginY - aboveLine2Adjustment;

        // Draw Top data fields or graph
        if(propTopPartShows == 2) {
            var bottomLabelSpace = propGraphXAxisLabels ? labelHeight + 2 : 0;
            yn3 = yn2 - marginY - graphHeight - bottomLabelSpace;
            graphRenderer.drawGraph(dc, values[:dataGraph1], values[:dataGraph1b], centerX, yn3, graphHeight, theme.colors);
        } else {
            var top_data_height = marginY;
            var top_field_font = fontTinyData;
            var top_field_center_offset = 20;
            if(propTopPartShows == 1) { top_field_center_offset = labelHeight; }
            if(propLabelVisibility == 0 or propLabelVisibility == 3) {
                // Top 2 fields: Labels
                dc.setColor(theme.colors[fieldLbl], Graphics.COLOR_TRANSPARENT);
                dc.drawText(centerX - top_field_center_offset, yn3, fontLabel, values[:dataLabelTopLeft], Graphics.TEXT_JUSTIFY_RIGHT);
                dc.drawText(centerX + top_field_center_offset, yn3, fontLabel, values[:dataLabelTopRight], Graphics.TEXT_JUSTIFY_LEFT);

                top_data_height = labelHeight + halfMarginY;
            }

            dc.setColor(theme.colors[dataVal], Graphics.COLOR_TRANSPARENT);
            if(propTopPartShows == 0) {
                // Top 2 fields: Values
                dc.drawText(centerX - top_field_center_offset, yn3 + top_data_height, top_field_font, values[:dataTopLeft], Graphics.TEXT_JUSTIFY_RIGHT);
                dc.drawText(centerX + top_field_center_offset, yn3 + top_data_height, top_field_font, values[:dataTopRight], Graphics.TEXT_JUSTIFY_LEFT);

                // Draw Moon
                dc.setColor(theme.colors[moon], Graphics.COLOR_TRANSPARENT);
                dc.drawText(centerX, yn3 + ((top_data_height + tinyDataHeight) / 2) + 2, fontMoon, values[:dataMoon], Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            } else {
                // Top 2 fields: Just values (larger)
                if(top_data_height == marginY) { top_field_font = fontSmallData; }
                dc.drawText(centerX - top_field_center_offset, yn3 + top_data_height, top_field_font, values[:dataTopLeft], Graphics.TEXT_JUSTIFY_RIGHT);
                dc.drawText(centerX + top_field_center_offset, yn3 + top_data_height, top_field_font, values[:dataTopRight], Graphics.TEXT_JUSTIFY_LEFT);
            }
        }

        // Draw Lines above clock
        dc.setColor(theme.colors[dataVal], Graphics.COLOR_TRANSPARENT);
        dc.drawText(centerX, yn2, fontSmallData, values[:dataAboveLine1], Graphics.TEXT_JUSTIFY_CENTER);
        dc.drawText(centerX, yn1, fontSmallData, values[:dataAboveLine2], Graphics.TEXT_JUSTIFY_CENTER);        

        if(!aod) {
            // Draw Clock
            // "Just the outline" needs the outline font, which only AMOLED watches have
            if(propClockOutlineStyle != 5 or fontClockOutline == null) {
                dc.setColor(theme.colors[clockBg], Graphics.COLOR_TRANSPARENT);
                if(propShowClockBg and !aod) {
                    dc.drawText(baseX, baseY, fontClock, clockBgText, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
                }
                dc.setColor(theme.colors[clock], Graphics.COLOR_TRANSPARENT);
                dc.drawText(baseX, baseY, fontClock, values[:dataClock], Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

                // Draw clock gradient
                if(drawGradient != null and theme.colors[bg] == 0x000000 and !aod) {
                    dc.drawBitmap(centerX - halfClockWidth, baseY - halfClockHeight, drawGradient);
                }
            }

            if(propClockOutlineStyle == 2 or propClockOutlineStyle == 3 or propClockOutlineStyle == 5) {
                if(fontClockOutline != null) { // Someone has only bothered to draw this font for AMOLED sizes
                    // Draw outline
                    dc.setColor(theme.colors[outline], Graphics.COLOR_TRANSPARENT);
                    dc.drawText(baseX, baseY, fontClockOutline, values[:dataClock], Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
                }
            }
        } else { // AOD
            if(propClockOutlineStyle == 0 or propClockOutlineStyle == 2) {
                // Draw Clock
                dc.setColor(theme.colors[clock], Graphics.COLOR_TRANSPARENT);
                dc.drawText(baseX, baseY, fontClock, values[:dataClock], Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            }

            if(propClockOutlineStyle == 1 or propClockOutlineStyle == 2 or propClockOutlineStyle == 3 or propClockOutlineStyle == 5) {
                // Draw Outline
                dc.setColor(theme.colors[outline], Graphics.COLOR_TRANSPARENT);
                dc.drawText(baseX, baseY, fontClockOutline, values[:dataClock], Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            }

            if(propClockOutlineStyle == 4) {
                // Filled clock but outline color
                dc.setColor(theme.colors[outline], Graphics.COLOR_TRANSPARENT);
                dc.drawText(baseX, baseY, fontClock, values[:dataClock], Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            }
        }

        // Draw stress and body battery bars
        drawSideBars(dc, values);

        // Draw Line below clock
        var y1 = baseY + halfClockHeight + marginY;
        dc.setColor(theme.colors[date], Graphics.COLOR_TRANSPARENT);
        if(propDateAlignment == 0) {
            dc.drawText(baseX - halfClockWidth + textSideAdj, y1, fontSmallData, values[:dataBelow], Graphics.TEXT_JUSTIFY_LEFT);
        } else {
            dc.drawText(baseX, y1, fontSmallData, values[:dataBelow], Graphics.TEXT_JUSTIFY_CENTER);
        }
        
        // Draw seconds
        if(propShowSeconds) {
            if(skipClear) {
                dc.setColor(theme.colors[bg], theme.colors[bg]);
                dc.fillRectangle(baseX + halfClockWidth - textSideAdj - secondsClipWidth * 2, y1, secondsClipWidth * 2, smallDataHeight + 1);
                dc.setColor(theme.colors[date], Graphics.COLOR_TRANSPARENT);
            }
            dc.drawText(baseX + halfClockWidth - textSideAdj, y1, fontSmallData, values[:dataSeconds], Graphics.TEXT_JUSTIFY_RIGHT);
        }

        // Draw Notification count
        var notifStr = values[:dataNotifications] as String;
        if(notifStr.length() > 0) {
            dc.setColor(theme.colors[notif], Graphics.COLOR_TRANSPARENT);
            if(propDateAlignment == 0) {
                if(!propShowSeconds) { // No seconds, notification on right side
                    dc.drawText(baseX + halfClockWidth - textSideAdj, y1, fontSmallData, notifStr, Graphics.TEXT_JUSTIFY_RIGHT);
                } else {
                    var date_width = dc.getTextWidthInPixels(values[:dataBelow], fontSmallData);
                    var sec_width = dc.getTextWidthInPixels(values[:dataSeconds], fontSmallData); 
                    var date_right_edge = baseX - halfClockWidth + textSideAdj + date_width;
                    var sec_left = baseX + halfClockWidth - textSideAdj - sec_width;
                    // marginX from the seconds. With less room than that, the free space is split between
                    // both sides. A value too wide for the gap stays off the seconds and runs into the date.
                    var notif_width = dc.getTextWidthInPixels(notifStr, fontSmallData);
                    var margin = (sec_left - date_right_edge - notif_width) / 2;
                    if(margin > marginX) { margin = marginX; }
                    if(margin < marginX / 4) { margin = marginX / 4; }
                    var pos = sec_left - margin;
                    dc.drawText(pos, y1, fontSmallData, notifStr, Graphics.TEXT_JUSTIFY_RIGHT);
                }
            } else { // Date is centered, notification on left side
                dc.drawText(baseX - halfClockWidth, y1, fontSmallData, notifStr, Graphics.TEXT_JUSTIFY_LEFT);
            }
        }

        // Draw the three bottom data fields
        var digits = _activeFieldWidths;

        drawDataField(dc, fieldXCoords[0], fieldY, 3, values[:dataLabelBottomLeft], values[:dataBottomLeft], digits[0], fontBottomData, largeDataWidth * digits[0]);
        drawDataField(dc, fieldXCoords[1], fieldY, 3, values[:dataLabelBottomMiddle], values[:dataBottomMiddle], digits[1], fontBottomData, largeDataWidth * digits[1]);
        drawDataField(dc, fieldXCoords[2], fieldY, 3, values[:dataLabelBottomRight], values[:dataBottomRight], digits[2], fontBottomData, largeDataWidth * digits[2]);
        drawDataField(dc, fieldXCoords[3], fieldY, 3, values[:dataLabelBottomFourth], values[:dataBottomFourth], digits[3], fontBottomData, largeDataWidth * digits[3]);

        // Draw the 5 digit bottom field(s) and icons
        drawBottomFieldsWithIcons(dc, values);

        // Draw battery icon
        drawBatteryIcon(dc, values);
    }

    (:MIP)
    hidden function drawAOD(dc as Dc, now as Gregorian.Info, values as Dictionary) as Void { }

    (:AMOLED)
    hidden function drawAOD(dc as Dc, now as Gregorian.Info, values as Dictionary) as Void {
        dc.setColor(0x000000, 0x000000);
        dc.clear();

        if(propAodStyle == 2) {
            drawWatchface(dc, now, true, values, false);
            drawPattern(dc, 0x000000, (now.min % 3));
        } else if (propAodStyle == 1) {
            if(propClockOutlineStyle == 0 or propClockOutlineStyle == 2) {
                // Draw Clock
                dc.setColor(theme.colors[clock], Graphics.COLOR_TRANSPARENT);
                dc.drawText(baseX, baseY, fontClock, values[:dataClock], Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            }

            if(propClockOutlineStyle == 1 or propClockOutlineStyle == 2 or propClockOutlineStyle == 3 or propClockOutlineStyle == 5) {
                // Draw Outline
                dc.setColor(theme.colors[outline], Graphics.COLOR_TRANSPARENT);
                dc.drawText(baseX, baseY, fontClockOutline, values[:dataClock], Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            }

            if(propClockOutlineStyle == 4) {
                // Filled clock but outline color
                dc.setColor(theme.colors[outline], Graphics.COLOR_TRANSPARENT);
                dc.drawText(baseX, baseY, fontClock, values[:dataClock], Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            }

            // Draw clock gradient
            if(propClockGradientOverlay == 4 or propClockGradientOverlay == 5) {
                dc.drawBitmap(centerX - halfClockWidth, baseY - halfClockHeight - (now.min % 2), drawAODPattern);
            } else {
                dc.drawBitmap(centerX - halfClockWidth - (now.min % 2), baseY - halfClockHeight, drawAODPattern);
            }
            

            // Draw Line below clock
            var y1 = baseY + halfClockHeight + marginY;
            dc.setColor(theme.colors[dateDim], Graphics.COLOR_TRANSPARENT);
            if(propAodAlignment == 0) {
                dc.drawText(baseX - halfClockWidth + textSideAdj - (now.min % 3), y1, fontAODData, values[:dataAODLeft], Graphics.TEXT_JUSTIFY_LEFT);
            } else {
                dc.drawText(baseX - (now.min % 3), y1, fontAODData, values[:dataAODLeft], Graphics.TEXT_JUSTIFY_CENTER);
            }
            dc.drawText(baseX + halfClockWidth - textSideAdj - 2 - (now.min % 3), y1, fontAODData, values[:dataAODRight], Graphics.TEXT_JUSTIFY_RIGHT);
        }
    }

    (:AMOLED)
    hidden function drawPattern(dc as Dc, color as ColorType, offset as Number) as Void {
        var cols = (screenWidth / 20) + 1;
        var rows = (screenHeight / 20) + 1;
        var pattern = (propClockGradientOverlay == 4 or propClockGradientOverlay == 5)
            ? "UUUUUUUUUUUUUUUUUUUUUUUUU"
            : "SSSSSSSSSSSSSSSSSSSSSSSSS";
        var text = pattern.substring(0, cols);

        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        var i = 0;
        while(i < rows) {
            dc.drawText(0, i*20 + offset, fontIcons, text, Graphics.TEXT_JUSTIFY_LEFT);
            i++;
        }
    }

    hidden function drawDataField(dc as Dc, x as Number, y as Number, adjX as Number, label as String?, value as String, width as Number, font as FontResource, bgwidth as Number) as Number {
        if(value.length() == 0 and (label == null or label.length() == 0)) { return 0; }
        if(width == 0) { return 0; }

        var value_bg_width = bgwidth;//dc.getTextWidthInPixels(valueBg, font);
        var half_bg_width = value_bg_width / 2;
        var data_y = y;

        if((propLabelVisibility == 0 or propLabelVisibility == 2) and !(label == null)) {
            dc.setColor(theme.colors[fieldLbl], Graphics.COLOR_TRANSPARENT);
            if(propBottomFieldLabelAlignment == 0) {
                dc.drawText(x - half_bg_width + adjX, y, fontLabel, label, Graphics.TEXT_JUSTIFY_LEFT);
            } else {
                dc.drawText(x, y, fontLabel, label, Graphics.TEXT_JUSTIFY_CENTER);
            }
            data_y += labelHeight + labelMargin;
        }

        if(propShowDataBg) {
            var valueBg = (screenHeight == 360 and width == 5 and label == null)
                ? "$$$$$"
                : "#####".substring(0, width);
            dc.setColor(theme.colors[fieldBg], Graphics.COLOR_TRANSPARENT);
            dc.drawText(x - half_bg_width + adjX, data_y, font, valueBg, Graphics.TEXT_JUSTIFY_LEFT);
        }

        dc.setColor(theme.colors[dataVal], Graphics.COLOR_TRANSPARENT);
        if(propBottomFieldAlignment == 0) {
            dc.drawText(x - half_bg_width + adjX, data_y, font, value, Graphics.TEXT_JUSTIFY_LEFT);
        } else if (propBottomFieldAlignment == 1) {
            dc.drawText(x + adjX, data_y, font, value, Graphics.TEXT_JUSTIFY_CENTER);
        } else if (propBottomFieldAlignment == 2) {
            dc.drawText(x + half_bg_width - 1 + adjX, data_y, font, value, Graphics.TEXT_JUSTIFY_RIGHT);
        } else if (propBottomFieldAlignment == 3 and width != 5) {
            dc.drawText(x - half_bg_width + adjX, data_y, font, value, Graphics.TEXT_JUSTIFY_LEFT);
        } else if (propBottomFieldAlignment == 3 and width == 5) {
            dc.drawText(x + adjX, data_y, font, value, Graphics.TEXT_JUSTIFY_CENTER);
        }

        return value_bg_width;
    }

    hidden function isBatteryIconVisible() as Boolean {
        if(propBatteryVariant == 2) { return false; }
        if(propBatteryVariant == -1 and propFontSize == 1 and (propBottomFieldShows != -2 or propBottomField2Shows != -2)) { return false; }
        return true;
    }

    hidden function getBottomIconY(stepWidth as Number) as Number {
        if((propFontSize == 1 or batteryStepWidth != 0) and stepWidth == 0) {
            if(isBatteryIconVisible()) {
                // Battery icon uses a top-aligned drawText call, while the side icons use VCENTER.
                // Convert the battery icon's top position into the icon centerline so the icons sit alongside it.
                return getBatteryIconY() + (largeDataHeight / 2) + iconYAdj;
            }
            if(screenWidth <= 280) { return screenHeight - 28; }
            return screenHeight - 31;
        }

        return bottomFiveY + (largeDataHeight / 2) + iconYAdj + bottomIconYAdj;
    }

    (:Square)
    hidden function drawBottomFieldsWithIcons(dc as Dc, values as Dictionary) as Void {
        if (dualBottomFieldActive) {
            var field1Width = bottomDataWidth * 5;
            var field2Width = bottomDataWidth * 5;
            var field1Left = bottomFive1X - (field1Width / 2);
            var field2Left = bottomFive2X - (field2Width / 2);

            // Draw labels above fields - only for non-graph fields
            if (propLabelVisibility == 0 or propLabelVisibility == 2) {
                dc.setColor(theme.colors[fieldLbl], Graphics.COLOR_TRANSPARENT);
                if(!GraphRenderer.isGraphCode(propBottomFieldShows)) {
                    dc.drawText(field1Left, bottomFiveYOriginal, fontLabel, values[:dataLabelBottom], Graphics.TEXT_JUSTIFY_LEFT);
                }
                if(!GraphRenderer.isGraphCode(propBottomField2Shows)) {
                    dc.drawText(field2Left, bottomFiveYOriginal, fontLabel, values[:dataLabelBottom2], Graphics.TEXT_JUSTIFY_LEFT);
                }
            }

            // Draw both fields (graph or text)
            if(GraphRenderer.isGraphCode(propBottomFieldShows)) {
                bottomGraphRenderer.drawGraph(dc, values[:dataBottomGraph], values[:dataBottomGraph2b], bottomFive1X, bottomFiveY, largeDataHeight, theme.colors);
            } else {
                drawDataField(dc, bottomFive1X, bottomFiveY, 3, null, values[:dataBottom], 5, fontBottomData, field1Width);
            }

            if(GraphRenderer.isGraphCode(propBottomField2Shows)) {
                bottomGraphRenderer2.drawGraph(dc, values[:dataBottom2Graph], values[:dataBottom2Graph2b], bottomFive2X, bottomFiveY, largeDataHeight, theme.colors);
            } else {
                drawDataField(dc, bottomFive2X, bottomFiveY, 3, null, values[:dataBottom2], 5, fontBottomData, field2Width);
            }

            // Icons on outer edges
            drawIconWithOverlay(dc, field1Left - (marginX / 2),
                bottomFiveY + (largeDataHeight / 2) + iconYAdj,
                Graphics.TEXT_JUSTIFY_RIGHT, values[:dataIcon1], values[:dataIcon1Count] as String, values[:dataIcon1Color] as Number?);
            drawIconWithOverlay(dc, field2Left + field2Width + (marginX / 2) - 2,
                bottomFiveY + (largeDataHeight / 2) + iconYAdj,
                Graphics.TEXT_JUSTIFY_LEFT, values[:dataIcon2], values[:dataIcon2Count] as String, values[:dataIcon2Color] as Number?);
        } else {
            // Single field - graph or text
            var step_width;
            if(GraphRenderer.isGraphCode(propBottomFieldShows)) {
                bottomGraphRenderer.drawGraph(dc, values[:dataBottomGraph], values[:dataBottomGraph2b], centerX, bottomFiveY, largeDataHeight, theme.colors);
                step_width = bottomDataWidth * 5;
            } else {
                step_width = drawDataField(dc, centerX, bottomFiveY, 3, null, values[:dataBottom], 5, fontBottomData, bottomDataWidth * 5);
            }
            var iconY = getBottomIconY(step_width);

            // Draw icons
            if(propFontSize == 1 and step_width == 0) {
                if(screenWidth <= 280) {
                    step_width = 45;
                } else {
                    step_width = 65;
                }
                drawIconWithOverlay(dc, centerX - (step_width / 2) - (marginX / 2), iconY, Graphics.TEXT_JUSTIFY_RIGHT, values[:dataIcon1], values[:dataIcon1Count] as String, values[:dataIcon1Color] as Number?);
                drawIconWithOverlay(dc, centerX + (step_width / 2) + (marginX / 2) - 2, iconY, Graphics.TEXT_JUSTIFY_LEFT, values[:dataIcon2], values[:dataIcon2Count] as String, values[:dataIcon2Color] as Number?);
            } else {
                drawIconWithOverlay(dc, centerX - (step_width / 2) - (marginX / 2), iconY, Graphics.TEXT_JUSTIFY_RIGHT, values[:dataIcon1], values[:dataIcon1Count] as String, values[:dataIcon1Color] as Number?);
                drawIconWithOverlay(dc, centerX + (step_width / 2) + (marginX / 2) - 2, iconY, Graphics.TEXT_JUSTIFY_LEFT, values[:dataIcon2], values[:dataIcon2Count] as String, values[:dataIcon2Color] as Number?);
            }
        }
    }

    (:Round)
    hidden function drawBottomFieldsWithIcons(dc as Dc, values as Dictionary) as Void {
        // The field is only offset to make room for the battery icon when it is shown
        var batteryShown = isBatteryIconVisible();
        var fieldX = centerX + (batteryShown ? bottomFiveXAdj : 0);
        var font = (fontBottomCompactData != null) ? fontBottomCompactData : fontBottomData;

        var step_width;
        if(GraphRenderer.isGraphCode(propBottomFieldShows)) {
            bottomGraphRenderer.drawGraph(dc, values[:dataBottomGraph], values[:dataBottomGraph2b], fieldX, bottomFiveY, largeDataHeight, theme.colors);
            step_width = bottomDataWidth * 5;
        } else {
            step_width = drawDataField(dc, fieldX, bottomFiveY, 3, null, values[:dataBottom], 5, font, bottomDataWidth * 5);
        }
        if(step_width != 0 and batteryShown) { step_width += bottomFiveStepAdj; }
        var iconY = getBottomIconY(step_width);

        // Draw icons; with the bottom field hidden they sit on either side of the battery icon
        if(step_width == 0 and (propFontSize == 1 or batteryStepWidth != 0)) {
            if(propFontSize == 0) {
                step_width = batteryStepWidth;
            } else {
                step_width = (screenWidth <= 280) ? 45 : 65;
            }
        }
        drawIconWithOverlay(dc, centerX - (step_width / 2) - (marginX / 2), iconY, Graphics.TEXT_JUSTIFY_RIGHT, values[:dataIcon1], values[:dataIcon1Count] as String, values[:dataIcon1Color] as Number?);
        drawIconWithOverlay(dc, centerX + (step_width / 2) + (marginX / 2) - 2, iconY, Graphics.TEXT_JUSTIFY_LEFT, values[:dataIcon2], values[:dataIcon2Count] as String, values[:dataIcon2Color] as Number?);
    }

    hidden function drawIconWithOverlay(dc as Dc, x as Number, y as Number, justify as Number, iconStr as String, countStr as String, iconColor as Number?) as Void {
        if(iconStr.length() == 0) { return; }
        dc.setColor(iconColor != null ? iconColor : theme.colors[dataVal], Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, fontIcons, iconStr, justify | Graphics.TEXT_JUSTIFY_VCENTER);
        if(countStr.length() > 0) {
            var labelX = justify == Graphics.TEXT_JUSTIFY_RIGHT ? x - 8 : x + 10;
            var labelY = y - 4;
            if(screenWidth >= 390) {
                labelX = justify == Graphics.TEXT_JUSTIFY_RIGHT ? x - 5 : x + 14;
                labelY = y - 5;
            }
            dc.setColor(theme.colors[bg], Graphics.COLOR_TRANSPARENT);
            dc.drawText(labelX, labelY, fontLabel, countStr, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            dc.setColor(theme.colors[dataVal], Graphics.COLOR_TRANSPARENT);
        }
    }

    hidden function drawSideBars(dc as Dc, values as Dictionary) as Void {
        var abw = actualBarWidth;
        // The gap between the clock face and the bar is always barWidth (the base/narrow width),
        // so wider bars grow outward only — the inner edge stays fixed.
        var leftBarX  = centerX - halfClockWidth - barWidth - abw;
        var rightBarX = centerX + halfClockWidth + barWidth;

        if (values[:dataLeftBar] != null) {
            var useDynamic = (propLeftBarShows == 1 && propStressDynamicColor);
            drawOneBar(dc, leftBarX, centerX - halfClockWidth,
                values[:dataLeftBar], stress, propLeftBarShows, useDynamic);
        }
        if (values[:dataRightBar] != null) {
            var useDynamic = (propRightBarShows == 1 && propStressDynamicColor);
            drawOneBar(dc, rightBarX, centerX + halfClockWidth,
                values[:dataRightBar], bodybatt, propRightBarShows, useDynamic);
        }
    }

    // Draw one side bar.
    //   barX       - left X of the bar rectangle
    //   clockEdgeX - the clock-face edge nearest to this bar (used for movebar tick extent)
    //   barVal     - current value as a percentage (0–100, more for a beaten goal)
    //   baseColor  - default color index from theme.colors
    //   showsType  - what the bar is configured to show (6 = movebar)
    //   useDynamic - true when stress dynamic color should be applied
    hidden function drawOneBar(dc as Dc, barX as Number, clockEdgeX as Number,
                               barVal as Number, baseColor as Number,
                               showsType as Number, useDynamic as Boolean) as Void {
        var abw = actualBarWidth;
        // Scale bar height proportionally within the effective bar range.
        // maxSideBarHeight equals clockHeight when limitBarHeight is off, so
        // this formula is correct in both cases.
        var barHeight = Math.round(barVal * (maxSideBarHeight / 100.0)).toNumber();
        // A beaten goal makes the bar grow past the clock. That quirk is wanted: it shows by
        // how much. Only Limit Bar Height stops it.
        if (propLimitBarHeight && barHeight > maxSideBarHeight) { barHeight = maxSideBarHeight; }
        var barBottom = baseY + halfClockHeight + barBottomAdj;

        var barColor = useDynamic ? dataHelper.getStressColor(barVal) : theme.colors[baseColor];
        dc.setColor(barColor, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(barX, barBottom - barHeight, abw, barHeight);

        if (propLimitBarHeight && showsType != 6) {
            // Show a 1px line at the top of the usable bar range (not for movebar, which has its own ticks)
            dc.drawLine(barX, barBottom - maxSideBarHeight, barX + abw - 1, barBottom - maxSideBarHeight);
        }

        if (showsType == 6) {
            drawMoveBarTicks(dc, barX, clockEdgeX);
        }
    }

    hidden function drawMoveBarTicks(dc as Dc, barX as Number, clockEdgeX as Number) as Void {
        // Ticks span from the bar's outer edge to the clock face edge.
        // Works for both left (barX < clockEdgeX) and right (barX > clockEdgeX) bars.
        var x1 = barX < clockEdgeX ? barX : clockEdgeX;
        var x2 = barX < clockEdgeX ? clockEdgeX : barX + actualBarWidth;
        var barBottom = baseY + halfClockHeight + barBottomAdj;
        var scale = maxSideBarHeight / 100.0;

        dc.setColor(theme.colors[bg], Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawLine(x1, barBottom - (40 * scale), x2, barBottom - (40 * scale));
        dc.drawLine(x1, barBottom - (55 * scale), x2, barBottom - (55 * scale));
        dc.drawLine(x1, barBottom - (70 * scale), x2, barBottom - (70 * scale));
        dc.drawLine(x1, barBottom - (85 * scale), x2, barBottom - (85 * scale));
        dc.setPenWidth(1);
    }

    (:MIP)
    hidden function getBatteryIconY() as Number {
        if(propFontSize == 0) { return screenHeight - 20 + batteryHiddenYAdj; }
        return screenHeight - 28;
    }

    (:MIP)
    hidden function drawBatteryIcon(dc as Dc, values as Dictionary) {
        if(!isBatteryIconVisible()) { return; }

        var shared = (batteryXAdj != 0 and propBottomFieldShows != -2);
        var x = shared ? centerX + batteryXAdj : centerX;
        var y = shared ? bottomFiveY + batteryYAdj : getBatteryIconY();
        var lowBatt = values[:dataLowBattery] == true;

        dc.setColor(0x555555, Graphics.COLOR_TRANSPARENT);

        if(propFontSize == 0) {
            dc.drawText(x, y, fontIcons, "B", Graphics.TEXT_JUSTIFY_CENTER);
            dc.setColor(lowBatt ? 0xFF0000 : theme.colors[dataVal], Graphics.COLOR_TRANSPARENT);
            if(propBatteryVariant == 3 or propBatteryVariant == -1) {
                dc.drawText(x - 11, y + 3, fontBattery, values[:dataBattery], Graphics.TEXT_JUSTIFY_LEFT);
            } else {
                dc.drawText(x - 1, y + 3, fontBattery, values[:dataBattery], Graphics.TEXT_JUSTIFY_CENTER);
            }
        } else {
            dc.drawText(x, y, fontIcons, "C", Graphics.TEXT_JUSTIFY_CENTER);
            dc.setColor(lowBatt ? 0xFF0000 : theme.colors[dataVal], Graphics.COLOR_TRANSPARENT);
            if(propBatteryVariant == 3 or propBatteryVariant == -1) {
                dc.drawText(x - 19, y + 4, fontBattery, values[:dataBattery], Graphics.TEXT_JUSTIFY_LEFT);
            } else {
                dc.drawText(x - 1, y + 4, fontBattery, values[:dataBattery], Graphics.TEXT_JUSTIFY_CENTER);
            }
        }
    }

    (:AMOLED)
    hidden function getBatteryIconY() as Number {
        if(propFontSize == 0) { return screenHeight - 25; }
        return screenHeight - 33;
    }

    (:AMOLED)
    hidden function drawBatteryIcon(dc as Dc, values as Dictionary) {
        if(!isBatteryIconVisible()) { return; }
        var x = centerX;
        var y = getBatteryIconY();
        var lowBatt = values[:dataLowBattery] == true;
        dc.setColor(0x555555, Graphics.COLOR_TRANSPARENT);

        if(propFontSize == 0) {
            dc.drawText(x, y, fontIcons, "C", Graphics.TEXT_JUSTIFY_CENTER);
            dc.setColor(lowBatt ? 0xFF0000 : theme.colors[dataVal], Graphics.COLOR_TRANSPARENT);
            if(propBatteryVariant == 3 or propBatteryVariant == -1) {
                dc.drawText(x - 19, y + 4, fontBattery, values[:dataBattery], Graphics.TEXT_JUSTIFY_LEFT);
            } else { // centered when not a bar
                dc.drawText(x - 1, y + 4, fontBattery, values[:dataBattery], Graphics.TEXT_JUSTIFY_CENTER);
            }
        } else {
            dc.drawText(x, y, fontIcons, "T", Graphics.TEXT_JUSTIFY_CENTER);
            dc.setColor(lowBatt ? 0xFF0000 : theme.colors[dataVal], Graphics.COLOR_TRANSPARENT);
            if(propBatteryVariant == 3 or propBatteryVariant == -1) {
                dc.drawText(x - 26, y + 4, fontBattery, values[:dataBattery], Graphics.TEXT_JUSTIFY_LEFT);
            } else { // centered when not a bar
                dc.drawText(x - 1, y + 4, fontBattery, values[:dataBattery], Graphics.TEXT_JUSTIFY_CENTER);
            }
        }
    }

    // === SQUARE DEVICE SETUP ===

    (:Square)
    hidden function loadBottomField2Property() as Void {
        propBottomField2Shows = Application.Properties.getValue("bottomField2Shows") as Number;
        // With the first field hidden the second takes its place, centred
        if(propBottomFieldShows == -2) {
            propBottomFieldShows = propBottomField2Shows;
            propBottomField2Shows = -2;
        }
        bottomGraphRenderer2.clearCache();
    }

    (:Round)
    hidden function loadBottomField2Property() as Void {
        // No-op for non-square devices devices
    }

    (:Square)
    hidden function configureBottomGraphRenderer2(targetWidth as Number, halfWidth as Number) as Void {
        var ds = GraphRenderer.isGraphCode(propBottomField2Shows)
            ? GraphRenderer.graphCodeToDataSource(propBottomField2Shows) : 0;
        bottomGraphRenderer2.configure(
            graphBarWidth, graphBarSpacing, targetWidth, halfWidth, halfMarginY,
            fontLabel, labelHeight, ds, propBottomGraphStyle, false, false,
            0, propIs24H, propIsMetricDistance, propPressureUnit
        );
    }

    (:Round)
    hidden function configureBottomGraphRenderer2(targetWidth as Number, halfWidth as Number) as Void {
        // No-op for non-square devices
    }

}

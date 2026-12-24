import Toybox.Activity;
import Toybox.Application;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;

// Handles all value and label resolution for configurable fields.
// Holds references to WeatherDisplayHelper and ComplicationHelper, and stores
// a copy of all props it needs so the view does not need to pass them individually.
(:background_excluded)
class ValueResolver {

    // References to other helpers
    hidden var _weatherHelper as WeatherDisplayHelper;
    hidden var _dataHelper as DataHelper;

    // Weather and time data — updated via setWeatherData() each display cycle
    hidden var _weatherCondition as StoredWeather or Null;
    hidden var _cachedTempUnit as String = "C";
    (:initialized) hidden var _nowMoment as Time.Moment;
    (:initialized) hidden var _nowInfo as Gregorian.Info;

    // Stored props
    hidden var _propIs24H as Boolean = false;
    hidden var _propHourFormat as Number = 0;
    hidden var _propTzHourFormat as Number = 0;
    hidden var _propTzOffset1 as Number = 0;
    hidden var _propTzOffset2 as Number = 0;
    hidden var _propTzName1 as String = "";
    hidden var _propTzName2 as String = "";
    hidden var _propDateFormat as Number = 0;
    hidden var _propDateCustomFormat as String = "DDD, DD MMMM";
    hidden var _propWeekOffset as Number = 0;
    hidden var _propFontSize as Number = 0;
    hidden var _propIsMetricDistance as Boolean = true;
    hidden var _propPressureUnit as Number = 0;
    hidden var _propShowTempUnit as Boolean = true;
    hidden var _propWeatherFormat1 as String = "t w p";
    hidden var _propWeatherFormat2 as String = "c";
    hidden var _propSunriseFieldShows as Number = 39;
    hidden var _propSunsetFieldShows as Number = 40;
    hidden var _propLeftValueShows as Number = 6;
    hidden var _propMiddleValueShows as Number = 10;
    hidden var _propRightValueShows as Number = 0;
    hidden var _propFourthValueShows as Number = 0;

    // Cached labels (moved from View)
    public var strLabelTopLeft as String = "";
    public var strLabelTopRight as String = "";
    public var strLabelBottomLeft as String = "";
    public var strLabelBottomMiddle as String = "";
    public var strLabelBottomRight as String = "";
    public var strLabelBottomFourth as String = "";

    // Info message (moved from View)
    public var infoMessage as String = "";

    // Cached unit strings (loaded once on first use — these never change at runtime)
    hidden var _unitKcal as String? = null;
    hidden var _unitM as String? = null;
    hidden var _unitFt as String? = null;
    hidden var _unitSteps as String? = null;
    hidden var _unitPushes as String? = null;

    function initialize(weatherHelper as WeatherDisplayHelper, dataHelper as DataHelper) {
        _weatherHelper = weatherHelper;
        _dataHelper = dataHelper;
        _weatherCondition = null;
    }

    function configure(
        propIs24H as Boolean,
        propHourFormat as Number,
        propTzHourFormat as Number,
        propTzOffset1 as Number,
        propTzOffset2 as Number,
        propTzName1 as String,
        propTzName2 as String,
        propDateFormat as Number,
        propDateCustomFormat as String,
        propWeekOffset as Number,
        propFontSize as Number,
        propIsMetricDistance as Boolean,
        propPressureUnit as Number,
        propShowTempUnit as Boolean,
        propWeatherFormat1 as String,
        propWeatherFormat2 as String,
        propSunriseFieldShows as Number,
        propSunsetFieldShows as Number,
        propLeftValueShows as Number,
        propMiddleValueShows as Number,
        propRightValueShows as Number,
        propFourthValueShows as Number
    ) as Void {
        _propIs24H = propIs24H;
        _propHourFormat = propHourFormat;
        _propTzHourFormat = propTzHourFormat;
        _propTzOffset1 = propTzOffset1;
        _propTzOffset2 = propTzOffset2;
        _propTzName1 = propTzName1;
        _propTzName2 = propTzName2;
        _propDateFormat = propDateFormat;
        _propDateCustomFormat = propDateCustomFormat;
        _propWeekOffset = propWeekOffset;
        _propFontSize = propFontSize;
        _propIsMetricDistance = propIsMetricDistance;
        _propPressureUnit = propPressureUnit;
        _propShowTempUnit = propShowTempUnit;
        _propWeatherFormat1 = propWeatherFormat1;
        _propWeatherFormat2 = propWeatherFormat2;
        _propSunriseFieldShows = propSunriseFieldShows;
        _propSunsetFieldShows = propSunsetFieldShows;
        _propLeftValueShows = propLeftValueShows;
        _propMiddleValueShows = propMiddleValueShows;
        _propRightValueShows = propRightValueShows;
        _propFourthValueShows = propFourthValueShows;
    }

    // Update weather-related runtime data. Call once at the start of each display cycle.
    function setWeatherData(weatherCondition as StoredWeather or Null, cachedTempUnit as String, nowMoment as Time.Moment, nowInfo as Gregorian.Info) as Void {
        _weatherCondition = weatherCondition;
        _cachedTempUnit = cachedTempUnit;
        _nowMoment = nowMoment;
        _nowInfo = nowInfo;
    }

    function updateActiveLabels(fieldWidths as Array<Number>) as Void {
        strLabelTopLeft = getLabelByType(_propSunriseFieldShows, 1);
        strLabelTopRight = getLabelByType(_propSunsetFieldShows, 1);
        if (_propFontSize == 0) {
            strLabelBottomLeft = getLabelByType(_propLeftValueShows, fieldWidths[0] - 1);
            strLabelBottomMiddle = getLabelByType(_propMiddleValueShows, fieldWidths[1] - 1);
            strLabelBottomRight = getLabelByType(_propRightValueShows, fieldWidths[2] - 1);
            strLabelBottomFourth = getLabelByType(_propFourthValueShows, fieldWidths[3] - 1);
        } else { // Large text
            strLabelBottomLeft = getLabelByType(_propLeftValueShows, 1);
            strLabelBottomMiddle = getLabelByType(_propMiddleValueShows, 1);
            strLabelBottomRight = getLabelByType(_propRightValueShows, 1);
            strLabelBottomFourth = getLabelByType(_propFourthValueShows, 1);
        }
    }

    function getValueByTypeWithUnit(complicationType as Number, width as Number) as String {
        var value = getValueByType(complicationType, width);
        var unit = getUnitByType(complicationType);
        if (unit.length() > 0 && value.length() > 0) {
            return value + " " + unit;
        }
        return value;
    }

    // Range-split if chain rather than a switch: a Monkey C switch calls equals() once
    // per case, and this runs a dozen times per screen update. Add a new type to the
    // block that covers its number.
    function getValueByType(complicationType as Number, width as Number) as String {
        if (width == 0 || complicationType == -2) { return ""; }
        if (!((complicationType as Object?) instanceof Lang.Number)) { return ""; } // < and == below need one
        if (complicationType < 16) {
            if (complicationType == -1) { return formatDate(_propDateFormat, _propDateCustomFormat, _propFontSize, _propWeekOffset, _nowInfo); }
            if (complicationType == 0) { return _dataHelper.getActiveMinutesWeekFormatted(); }
            if (complicationType == 1) { return _dataHelper.getDailyActiveMinutesFormatted(); }
            if (complicationType == 2) { return _dataHelper.getDailyDistanceFormatted(_propIsMetricDistance, width); }
            if (complicationType == 3) { return _dataHelper.getFloorsClimbedFormatted(); }
            if (complicationType == 4) { return _dataHelper.getMetersClimbedFormatted(); }
            if (complicationType == 5) { return _dataHelper.getRecoveryTimeVal("%d"); }
            if (complicationType == 6) { return _dataHelper.getVo2RunFormatted(); }
            if (complicationType == 7) { return _dataHelper.getVo2BikeFormatted(); }
            if (complicationType == 8) { return _dataHelper.getRespirationRateFormatted(); }
            if (complicationType == 9) { return _dataHelper.getHeartRateFormatted(); }
            if (complicationType == 10) { return _dataHelper.getCaloriesFormatted(); }
            if (complicationType == 11) { return _dataHelper.getAltitudeMFormatted(); }
            if (complicationType == 12) { return _dataHelper.getStressFormatted(); }
            if (complicationType == 13) { return _dataHelper.getBBFormatted(); }
            if (complicationType == 14) { return _dataHelper.getAltitudeFtFormatted(); }
            if (complicationType == 15) { return secondaryTimezone(_propTzOffset1, width, _propIs24H, _propHourFormat, _propTzHourFormat); }
        } else if (complicationType < 35) {
            var distFactor = (_propIsMetricDistance ? 0.001 : 0.000621371) as Float;
            if (complicationType == 16) { return _dataHelper.getStepsFormatted(width); }
            if (complicationType == 17) { return _dataHelper.getRawDistanceMFormatted(); }
            if (complicationType == 18) { return _dataHelper.getWheelchairPushesFormatted(); }
            if (complicationType == 19) { return _dataHelper.getWeeklyDistanceFromComplication(true, distFactor, width); }
            if (complicationType == 20) { return _dataHelper.getWeeklyDistanceFromComplication(false, distFactor, width); }
            if (complicationType == 21) { return _dataHelper.getTrainingStatusVal(); }
            if (complicationType == 22 || complicationType == 26) { return getBarometricPressureFormatted(complicationType, width); }
            if (complicationType == 23) { return _dataHelper.getWeightKgFormatted(width); }
            if (complicationType == 24) { return _dataHelper.getWeightLbsFormatted(); }
            if (complicationType == 25) { return _dataHelper.getActiveCaloriesFormatted(); }
            if (complicationType == 27) { return getWeekNumberFormatted(); }
            if (complicationType == 28 || complicationType == 29) { return formatDistanceByWidth(_dataHelper.getWeeklyDistance() * (_propIsMetricDistance ? 0.00001 : 0.00000621371), width); }
            if (complicationType == 30) { return System.getSystemStats().battery.format("%d"); }
            if (complicationType == 31) { return _dataHelper.getBatteryDaysFormatted(); }
            if (complicationType == 32) { return _dataHelper.getNotificationCountFormatted(); }
            if (complicationType == 33) { return _dataHelper.getSolarIntensityFormatted(); }
            if (complicationType == 34) { return _weatherHelper.getSensorTemperatureFormatted(); }
        } else if (complicationType < 56) {
            if (complicationType == 35 || complicationType == 36) { return _weatherHelper.getSunriseOrSunsetFormatted(complicationType, width, _nowMoment); }
            if (complicationType == 37) { return secondaryTimezone(_propTzOffset2, width, _propIs24H, _propHourFormat, _propTzHourFormat); }
            if (complicationType == 38) {
                var ac = System.getDeviceSettings().alarmCount;
                return (ac != null) ? ac.format("%d") : "0";
            }
            if (complicationType == 39) { return _weatherHelper.getHighTempFormatted(); }
            if (complicationType == 40) { return _weatherHelper.getLowTempFormatted(); }
            if (complicationType == 41) { return _weatherHelper.getTemperature(); }
            if (complicationType == 42) { return _weatherHelper.getPrecipFormatted(width); }
            if (complicationType == 43) { return _weatherHelper.getNextSunEventFormatted(width); }
            if (complicationType == 44) { return getDateTimeGroup(); }
            if (complicationType == 45) { return _dataHelper.getCalendarEventVal(width); }
            if (complicationType == 46) { return _dataHelper.getActiveTotalCaloriesFormatted(); }
            if (complicationType == 47) { return _dataHelper.getPulseOxVal("%d"); }
            if (complicationType == 48) { return _dataHelper.getLocationDecDegFormatted(); }
            if (complicationType == 49) { return _dataHelper.getLocationMgrsFormatted(); }
            if (complicationType == 50) { return _dataHelper.getLocationAccuracyFormatted(width); }
            if (complicationType == 51) { return _weatherHelper.getUVIndex(); }
            if (complicationType == 52) { return _weatherHelper.getHumidity(); }
            if (complicationType == 53) { return _dataHelper.getCgmReading(); }
            if (complicationType == 54) { return _dataHelper.getCgmAge(); }
            if (complicationType == 55) { return _weatherHelper.getFeelsLike(); }
        } else {
            var distFactor = (_propIsMetricDistance ? 0.001 : 0.000621371) as Float;
            if (complicationType == 75) { return _weatherHelper.getMaxUvIndexNext8h(); }
            if (complicationType == 56) { return hoursToNextSunEvent(_weatherCondition); }
            if (complicationType == 57) { return _dataHelper.getRestingHeartRateFormatted(); }
            if (complicationType == 58 || complicationType == 59 || (complicationType >= 65 && complicationType <= 67)) { return _dataHelper.getRecentActivityDistFormatted(complicationType, distFactor, width); }
            if (complicationType == 60) { return _weatherHelper.getWeatherLine(true, _propWeatherFormat1); }
            if (complicationType == 61) { return _weatherHelper.getWeatherLine(false, _propWeatherFormat2); }
            if (complicationType == 62) { return _dataHelper.getActiveHoursWeekFormatted(); }
            if (complicationType == 63 || complicationType == 64) { return _weatherHelper.getCivilTwilightFormatted(complicationType, width); }
            if (complicationType == 68) { return _dataHelper.getDailyCounterFormatted(_nowInfo); }
            if (complicationType == 69) { return _weatherHelper.getNextCivilTwilightEventFormatted(width); }
            if (complicationType == 72 || complicationType == 73) { return _weatherHelper.getGoldenHourFormatted(complicationType, width); }
            if (complicationType == 74) { return getMoonIllumination(); }
            if (complicationType == 76) { return _dataHelper.getSleepScoreFormatted(); }
        }
        return "";
    }

    hidden function getBarometricPressureFormatted(complicationType as Number, width as Number) as String {
        var info = Activity.getActivityInfo();
        if (complicationType == 22 && (info has :rawAmbientPressure) && info.rawAmbientPressure != null) {
            return formatPressure(info.rawAmbientPressure / 100.0, width, _propPressureUnit);
        }
        if (complicationType == 26 && (info has :meanSeaLevelPressure) && info.meanSeaLevelPressure != null) {
            return formatPressure(info.meanSeaLevelPressure / 100.0, width, _propPressureUnit);
        }
        return "";
    }

    hidden function getWeekNumberFormatted() as String {
        return isoWeekNumber(_nowInfo.year, _nowInfo.month, _nowInfo.day, _propWeekOffset).format("%d");
    }

    hidden function getMoonIllumination() as String {
        // Moon phase is a UTC-anchored calculation; using the device's local
        // date here would shift the result by up to a day depending on timezone.
        var utcNow = Time.Gregorian.utcInfo(_nowMoment, Time.FORMAT_SHORT);
        return moonIlluminationPercent(utcNow.year, utcNow.month, utcNow.day).format("%d");
    }

    hidden function getUnitByType(complicationType as Number) as String {
        if (!((complicationType as Object?) instanceof Lang.Number) || complicationType < 10 || complicationType > 46) { return ""; }
        if (complicationType == 10 || complicationType == 25 || complicationType == 46) {
            if (_unitKcal == null) { _unitKcal = Application.loadResource(Rez.Strings.UNIT_KCAL) as String; }
            return _unitKcal as String;
        }
        if (complicationType == 11) {
            if (_unitM == null) { _unitM = Application.loadResource(Rez.Strings.UNIT_M) as String; }
            return _unitM as String;
        }
        if (complicationType == 14) {
            if (_unitFt == null) { _unitFt = Application.loadResource(Rez.Strings.UNIT_FT) as String; }
            return _unitFt as String;
        }
        if (complicationType == 16) {
            if (_unitSteps == null) { _unitSteps = Application.loadResource(Rez.Strings.UNIT_STEPS) as String; }
            return _unitSteps as String;
        }
        if (complicationType == 18) {
            if (_unitPushes == null) { _unitPushes = Application.loadResource(Rez.Strings.UNIT_PUSHES) as String; }
            return _unitPushes as String;
        }
        return "";
    }

    function getLabelByType(complicationType as Number, labelSize as Number) as String {
        // labelSize 1 = short, 2 = mid
        if(complicationType == 15) { return _propTzName1.toUpper() + ":"; }
        if(complicationType == 37) { return _propTzName2.toUpper() + ":"; }
        switch(complicationType) {
            case 0: return formatLabel(Rez.Strings.LABEL_WMIN_1, Rez.Strings.LABEL_WMIN_2, labelSize);
            case 62: return formatLabel(Rez.Strings.LABEL_WHRS_1, Rez.Strings.LABEL_WHRS_2, labelSize);
            case 1: return formatLabel(Rez.Strings.LABEL_DMIN_1, Rez.Strings.LABEL_DMIN_2, labelSize);
            case 2:
                if(_propIsMetricDistance) { return formatLabel(Rez.Strings.LABEL_DKM_1, Rez.Strings.LABEL_DKM_2, labelSize); }
                return formatLabel(Rez.Strings.LABEL_DMI_1, Rez.Strings.LABEL_DMI_2, labelSize);
            case 3: return Application.loadResource(Rez.Strings.LABEL_FLOORS);
            case 4: return formatLabel(Rez.Strings.LABEL_CLIMB_1, Rez.Strings.LABEL_CLIMB_2, labelSize);
            case 5: return formatLabel(Rez.Strings.LABEL_RECOV_1, Rez.Strings.LABEL_RECOV_2, labelSize);
            case 6: return formatLabel(Rez.Strings.LABEL_VO2_1, Rez.Strings.LABEL_VO2RUN_2, labelSize);
            case 7: return formatLabel(Rez.Strings.LABEL_VO2_1, Rez.Strings.LABEL_VO2BIKE_2, labelSize);
            case 8: return formatLabel(Rez.Strings.LABEL_RESP_1, Rez.Strings.LABEL_RESP_2, labelSize);
            case 9: return Application.loadResource(Rez.Strings.LABEL_HR);
            case 10: return formatLabel(Rez.Strings.LABEL_CAL_1, Rez.Strings.LABEL_CAL_2, labelSize);
            case 11: return formatLabel(Rez.Strings.LABEL_ALT_1, Rez.Strings.LABEL_ALT_2, labelSize);
            case 12: return Application.loadResource(Rez.Strings.LABEL_STRESS);
            case 13: return formatLabel(Rez.Strings.LABEL_BBAT_1, Rez.Strings.LABEL_BBAT_2, labelSize);
            case 14: return formatLabel(Rez.Strings.LABEL_ALT_1, Rez.Strings.LABEL_ALT_2, labelSize);
            case 16: return Application.loadResource(Rez.Strings.LABEL_STEPS);
            case 17: return formatLabel(Rez.Strings.LABEL_DIST_1, Rez.Strings.LABEL_DIST_2, labelSize);
            case 18: return Application.loadResource(Rez.Strings.LABEL_PUSHES);
            case 66:
            case 67:
                if(_propIsMetricDistance) { return formatLabel(Rez.Strings.LABEL_MKM_1, Rez.Strings.LABEL_MRUNKM_2, labelSize); }
                return formatLabel(Rez.Strings.LABEL_MMI_1, Rez.Strings.LABEL_MRUNMI_2, labelSize);
            case 58:
            case 19:
                if(_propIsMetricDistance) { return formatLabel(Rez.Strings.LABEL_WKM_1, Rez.Strings.LABEL_WRUNM_2, labelSize); }
                return formatLabel(Rez.Strings.LABEL_WMI_1, Rez.Strings.LABEL_WRUNMI_2, labelSize);
            case 59:
            case 20:
                if(_propIsMetricDistance) { return formatLabel(Rez.Strings.LABEL_WKM_1, Rez.Strings.LABEL_WBIKEKM_2, labelSize); }
                return formatLabel(Rez.Strings.LABEL_WMI_1, Rez.Strings.LABEL_WBIKEMI_2, labelSize);
            case 21: return Application.loadResource(Rez.Strings.LABEL_TRAINING);
            case 22: return Application.loadResource(Rez.Strings.LABEL_PRESSURE);
            case 23: return formatLabel(Rez.Strings.LABEL_KG_1, Rez.Strings.LABEL_WEIGHT_2, labelSize);
            case 24: return formatLabel(Rez.Strings.LABEL_LBS_1, Rez.Strings.LABEL_WEIGHT_2, labelSize);
            case 25: return formatLabel(Rez.Strings.LABEL_ACAL_1, Rez.Strings.LABEL_ACAL_2, labelSize);
            case 26: return Application.loadResource(Rez.Strings.LABEL_PRESSURE);
            case 27: return Application.loadResource(Rez.Strings.LABEL_WEEK);
            case 29:
            case 28:
                if(_propIsMetricDistance) { return formatLabel(Rez.Strings.LABEL_WKM_1, Rez.Strings.LABEL_WDISTKM_2, labelSize); }
                return formatLabel(Rez.Strings.LABEL_WMI_1, Rez.Strings.LABEL_WDISTMI_2, labelSize);
            case 30: return formatLabel(Rez.Strings.LABEL_BATT_1, Rez.Strings.LABEL_BATT_2, labelSize);
            case 31: return formatLabel(Rez.Strings.LABEL_BATTD_1, Rez.Strings.LABEL_BATTD_2, labelSize);
            case 32: return formatLabel(Rez.Strings.LABEL_NOTIFS_1, Rez.Strings.LABEL_NOTIFS_1, labelSize);
            case 33: return formatLabel(Rez.Strings.LABEL_SUN_1, Rez.Strings.LABEL_SUNINT_2, labelSize);
            case 34: return formatLabel(Rez.Strings.LABEL_TEMP_1, Rez.Strings.LABEL_STEMP_2, labelSize);
            case 35: return formatLabel(Rez.Strings.LABEL_SUNRISE_1, Rez.Strings.LABEL_SUNRISE_2, labelSize);
            case 36: return formatLabel(Rez.Strings.LABEL_SUNSET_1, Rez.Strings.LABEL_SUNSET_2, labelSize);
            case 38: return formatLabel(Rez.Strings.LABEL_ALARM_1, Rez.Strings.LABEL_ALARM_2, labelSize);
            case 39: return formatLabel(Rez.Strings.LABEL_HIGH_1, Rez.Strings.LABEL_HIGH_2, labelSize);
            case 40: return formatLabel(Rez.Strings.LABEL_LOW_1, Rez.Strings.LABEL_LOW_2, labelSize);
            case 41: return formatLabel(Rez.Strings.LABEL_TEMP_1, Rez.Strings.LABEL_TEMP_1, labelSize);
            case 42: return formatLabel(Rez.Strings.LABEL_PRECIP_1, Rez.Strings.LABEL_PRECIP_1, labelSize);
            case 43: return formatLabel(Rez.Strings.LABEL_NEXTSUN_1, Rez.Strings.LABEL_NEXTSUN_2, labelSize);
            case 45: return formatLabel(Rez.Strings.LABEL_NEXTCAL_1, Rez.Strings.LABEL_NEXTCAL_2, labelSize);
            case 47: return formatLabel(Rez.Strings.LABEL_OX_1, Rez.Strings.LABEL_OX_2, labelSize);
            case 50: return formatLabel(Rez.Strings.LABEL_ACC_1, Rez.Strings.LABEL_ACC_2, labelSize);
            case 51: return formatLabel(Rez.Strings.LABEL_UV_1, Rez.Strings.LABEL_UV_2, labelSize);
            case 75: return formatLabel(Rez.Strings.LABEL_UVMAX_1, Rez.Strings.LABEL_UVMAX_2, labelSize);
            case 52: return formatLabel(Rez.Strings.LABEL_HUM_1, Rez.Strings.LABEL_HUM_2, labelSize);
            case 53: return WatchUi.loadResource(Rez.Strings.LABEL_CGM) as String;
            case 54: return WatchUi.loadResource(Rez.Strings.LABEL_CGMAGE) as String;
            case 55: return formatLabel(Rez.Strings.LABEL_FL, Rez.Strings.LABEL_FL_2, labelSize);
            case 56: return formatLabel(Rez.Strings.LABEL_HRS_NEXT_SUN_EVENT_1, Rez.Strings.LABEL_HRS_NEXT_SUN_EVENT_1, labelSize);
            case 57: return formatLabel(Rez.Strings.LABEL_RHR_1, Rez.Strings.LABEL_RHR_2, labelSize);
            case 63: return Application.loadResource(Rez.Strings.LABEL_DAWN_1) as String;
            case 64: return Application.loadResource(Rez.Strings.LABEL_DUSK_1) as String;
            case 65:
                if(_propIsMetricDistance) { return formatLabel(Rez.Strings.LABEL_WKM_1, Rez.Strings.LABEL_WSWIMKM_2, labelSize); }
                return formatLabel(Rez.Strings.LABEL_WMI_1, Rez.Strings.LABEL_WSWIMMI_2, labelSize);
            case 68: return formatLabel(Rez.Strings.LABEL_CNT_1, Rez.Strings.LABEL_CNT_2, labelSize);
            case 69: return formatLabel(Rez.Strings.LABEL_NEXTTWI_1, Rez.Strings.LABEL_NEXTTWI_2, labelSize);
            case 70: return Application.loadResource(Rez.Strings.LABEL_MOONRISE_1) as String;
            case 71: return Application.loadResource(Rez.Strings.LABEL_MOONSET_1) as String;
            case 72: return formatLabel(Rez.Strings.LABEL_GOLDEND_1, Rez.Strings.LABEL_GOLDEND_2, labelSize);
            case 73: return formatLabel(Rez.Strings.LABEL_GOLDENS_1, Rez.Strings.LABEL_GOLDENS_2, labelSize);
            case 74: return formatLabel(Rez.Strings.LABEL_MOON_ILLUM_1, Rez.Strings.LABEL_MOON_ILLUM_2, labelSize);
            case 76: return Application.loadResource(Rez.Strings.LABEL_SLEEP);
        }
        return "";
    }

}

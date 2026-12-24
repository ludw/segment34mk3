// Graph data fetching and rendering

import Toybox.ActivityMonitor;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.SensorHistory;
import Toybox.Time;
import Toybox.UserProfile;
import Toybox.WatchUi;

class GraphRenderer {

    // Mini graph field codes: 100–112 map to graph data sources 0–12.
    // Used by bottomFieldShows / bottomField2Shows to select a graph instead of a data value.
    static function isGraphCode(code as Number) as Boolean {
        return code >= 100 and code <= 112;
    }

    // Length in seconds of the sensor-history window a graph covers.
    // Pressure history (data source 4) covers 6 hours since it changes slowly; everything else is 2 hours.
    static function historyWindowSecs(dataSource as Number) as Number {
        return dataSource == 4 ? 21600 : 7200;
    }

    static function graphCodeToDataSource(code as Number) as Number {
        return code - 100;
    }

    // Computes [yMinHpa, yMaxHpa] for the 6h barometric pressure graph.
    // Guarantees at least 0.5 hPa padding on each side and a minimum 6 hPa window
    // so steady pressure sits near 50% height while 2–6 hPa weather trends are clearly visible.
    static function pressureBoundsHpa(minPa as Numeric, maxPa as Numeric) as Array<Float> {
        var minHpa = minPa.toFloat() / 100.0f;
        var maxHpa = maxPa.toFloat() / 100.0f;
        var yMin = Math.floor(minHpa - 0.5f).toFloat();
        var yMax = Math.ceil(maxHpa + 0.5f).toFloat();
        if (yMax - yMin < 6.0f) {
            var mid = (minHpa + maxHpa) / 2.0f;
            yMin = Math.round(mid - 3.0f).toFloat();
            yMax = yMin + 6.0f;
        }
        return [yMin, yMax];
    }

    // Bottom of the elevation graph: a little below the lowest reading, also below sea level.
    static function elevationBase(minM as Numeric) as Float {
        return Math.floor(minM * (minM < 0 ? 1.1 : 0.9)).toFloat();
    }

    // Layout params (set via configure())
    hidden var _barWidth as Number = 2;
    hidden var _barSpacing as Number = 2;
    hidden var _targetWidth as Number = 40;
    hidden var _halfWidth as Number = 0;
    hidden var _halfMarginY as Number = 0;
    hidden var _fontLabel as WatchUi.FontResource?;
    hidden var _labelHeight as Number = 8;

    // Props (set via configure())
    hidden var _propGraphData as Number = 0;
    hidden var _propGraphStyle as Number = 0;
    hidden var _propGraphXAxisLabels as Boolean = false;
    hidden var _propGraphYAxisLabels as Boolean = false;
    hidden var _xLabelYOffset as Number = 0;
    hidden var _propIs24H as Boolean = false;
    var tempUnit as String = "C";
    hidden var _propIsMetricDistance as Boolean = true;
    hidden var _propPressureUnit as Number = 0;

    // State — written by getDataArrayByType, read by draw functions
    var graphGoalLine as Number? = null;
    var cachedGraphYMin as Float = 0.0;
    var cachedGraphYMax as Float = 100.0;
    var cachedGraphData2 as Array<Number>? = null;

    // X-axis label cache: recomputed once per minute, not every frame
    hidden var _cachedXLabelEpochMin as Number = -1;
    hidden var _cachedXLabelLeft as String = "";
    hidden var _cachedXLabelRight as String = "";

    // Data cache: avoids expensive SensorHistory iteration on sub-minute updates.
    // Shared by top graph and mini graph — each GraphRenderer instance caches independently.
    hidden var _cachedData as Array<Number>? = null;
    hidden var _cachedDataSource as Number = -1;
    hidden var _cachedMinute as Number = -1;

    function initialize() {}

    // Returns cached graph data, re-fetching only when the minute changes or the data source changes.
    // SensorHistory updates at most once per minute, so more frequent reads are wasted CPU.
    function getCachedDataArray(dataSource as Number, currentMinute as Number) as Array<Number>? {
        if(_cachedData == null or currentMinute != _cachedMinute or dataSource != _cachedDataSource) {
            _cachedData = getDataArrayByType(dataSource);
            _cachedDataSource = dataSource;
            _cachedMinute = currentMinute;
        }
        return _cachedData;
    }

    function clearCache() as Void {
        _cachedData = null;
        _cachedXLabelEpochMin = -1;
    }

    function configure(
        barWidth as Number,
        barSpacing as Number,
        targetWidth as Number,
        halfWidth as Number,
        halfMarginY as Number,
        fontLabel as WatchUi.FontResource?,
        labelHeight as Number,
        propGraphData as Number,
        propGraphStyle as Number,
        propGraphXAxisLabels as Boolean,
        propGraphYAxisLabels as Boolean,
        xLabelYOffset as Number,
        propIs24H as Boolean,
        propIsMetricDistance as Boolean,
        propPressureUnit as Number
    ) as Void {
        _barWidth = barWidth;
        _barSpacing = barSpacing;
        _targetWidth = targetWidth;
        _halfWidth = halfWidth;
        _halfMarginY = halfMarginY;
        _fontLabel = fontLabel;
        _labelHeight = labelHeight;
        _propGraphData = propGraphData;
        _propGraphStyle = propGraphStyle;
        _propGraphXAxisLabels = propGraphXAxisLabels;
        _propGraphYAxisLabels = propGraphYAxisLabels;
        _xLabelYOffset = xLabelYOffset;
        _propIs24H = propIs24H;
        _propIsMetricDistance = propIsMetricDistance;
        _propPressureUnit = propPressureUnit;
        // Invalidate X-axis label cache: graph type / time format may have changed.
        _cachedXLabelEpochMin = -1;
    }

    function drawGraph(dc as Graphics.Dc, data as Array<Number>?, data2 as Array<Number>?, x as Number, y as Number, h as Number, themeColors as Array<Graphics.ColorType>) as Void {
        if(data == null || data.size() == 0) { return; }
        var scale = 100.0 / h;
        var bw = _barWidth;
        var bs = _barSpacing;

        if(_propGraphYAxisLabels) { y = y + _halfMarginY; }

        if(_propGraphData == 11 or _propGraphData == 12) {
            // Precipitation: fill graph area with tighter spacing than daily data
            var n = data.size();
            bs = 2;
            bw = Math.round((_halfWidth.toFloat() * 2 - bs.toFloat() * (n - 1)) / n).toNumber();
            if(bw < 2) { bw = 2; }
        } else if(_propGraphData >= 8) {
            // Daily data mode: bar widths fill the device's graph area
            var n = data.size();
            bs = 6;
            bw = Math.round((_halfWidth.toFloat() * 2 - bs.toFloat() * (n - 1)) / n).toNumber();
            if(bw < 4) { bw = 4; }
        }
        var half_width = Math.round((data.size() * (bw + bs)) / 2);

        // Shift right when Y-axis labels are shown, to create space for Y-axis labels on the left
        var xShift = _propGraphYAxisLabels ? 10 : 0;

        if(_propGraphStyle > 0) {
            // Line graph: fixed total width regardless of data point count
            half_width = _halfWidth;
            drawLineGraph(dc, data, x + xShift, y, h, half_width, scale, themeColors);
        } else {
            drawBarGraph(dc, data, data2, x + xShift, y, h, half_width, bw, bs, scale, themeColors);
        }
    }

    hidden function drawBarGraph(dc as Graphics.Dc, data as Array<Number>, data2 as Array<Number>?, x as Number, y as Number, h as Number, half_width as Number, bw as Number, bs as Number, scale as Float, themeColors as Array<Graphics.ColorType>) as Void {
        var graphLeft = x - half_width;
        var graphRight = x + half_width;

        if(_propGraphXAxisLabels || _propGraphYAxisLabels) {
            dc.setColor(themeColors[fieldLbl], Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(1);
            dc.drawLine(graphLeft, y + h, graphRight, y + h);   // X axis
            dc.drawLine(graphLeft, y, graphLeft, y + h);         // Y axis
        }

        if(_propGraphYAxisLabels) {
            dc.setColor(themeColors[dataVal], Graphics.COLOR_TRANSPARENT);
            var maxStr = formatYAxisLabel(cachedGraphYMax);
            dc.drawText(graphLeft - 2, y - 3, _fontLabel, maxStr, Graphics.TEXT_JUSTIFY_RIGHT);
            var minStr = formatYAxisLabel(cachedGraphYMin);
            dc.drawText(graphLeft - 2, y - 3 + h - _labelHeight, _fontLabel, minStr, Graphics.TEXT_JUSTIFY_RIGHT);
        }

        if(_propGraphXAxisLabels) {
            var leftLabel = getGraphXLabel(true);
            var rightLabel = getGraphXLabel(false);
            dc.setColor(themeColors[dataVal], Graphics.COLOR_TRANSPARENT);
            dc.drawText(graphLeft, y + h + _xLabelYOffset, _fontLabel, leftLabel, Graphics.TEXT_JUSTIFY_LEFT);
            dc.drawText(graphRight, y + h + _xLabelYOffset, _fontLabel, rightLabel, Graphics.TEXT_JUSTIFY_RIGHT);
        }

        if(graphGoalLine != null) {
            var goal_y = y + (h - Math.round(graphGoalLine / scale).toNumber());
            dc.setColor(themeColors[fieldLbl], Graphics.COLOR_TRANSPARENT);
            dc.drawLine(graphLeft, goal_y, graphRight, goal_y);
        }

        dc.setColor(themeColors[clock], Graphics.COLOR_TRANSPARENT);
        // Everything that is the same for all bars is worked out before the loop:
        // this runs for every bar on every second while the watch is awake.
        var count = data.size();
        var stackedCount = data2 != null ? data2.size() : 0;
        var isStress = _propGraphData == 7;
        var isDaily = _propGraphData >= 8;
        var bottom = y + h;
        var step = bw + bs;
        var bar_x = graphLeft - step;
        for(var i = 0; i < count; i++) {
            bar_x += step;
            var value = data[i];
            if(value == -1) { continue; } // gap (e.g. stress not measurable)
            if(isStress) {
                dc.setColor(getStressColor(value), Graphics.COLOR_TRANSPARENT);
            }
            if(isDaily && value == 0) {
                // Zero value: draw a 1px stub
                dc.setColor(themeColors[dateDim], Graphics.COLOR_TRANSPARENT);
                dc.fillRectangle(bar_x, bottom - 1, bw, 1);
                dc.setColor(themeColors[clock], Graphics.COLOR_TRANSPARENT);
                continue;
            }
            var bar_height = Math.round(value / scale).toNumber();
            if(i < stackedCount && data2[i] > 0) {
                // Stacked bar: bottom = moderate (date color), top = vigorous (clock color)
                var vigorous_height = Math.round(data2[i] / scale).toNumber();
                if(vigorous_height > bar_height) { vigorous_height = bar_height; }
                var moderate_height = bar_height - vigorous_height;
                if(moderate_height > 0) {
                    dc.setColor(themeColors[date], Graphics.COLOR_TRANSPARENT);
                    dc.fillRectangle(bar_x, bottom - bar_height, bw, moderate_height);
                }
                dc.setColor(themeColors[clock], Graphics.COLOR_TRANSPARENT);
                dc.fillRectangle(bar_x, bottom - vigorous_height, bw, vigorous_height);
            } else {
                dc.fillRectangle(bar_x, bottom - bar_height, bw, bar_height);
            }
        }
    }

    hidden function drawLineGraph(dc as Graphics.Dc, data as Array<Number>, x as Number, y as Number, h as Number, half_width as Number, scale as Float, themeColors as Array<Graphics.ColorType>) as Void {
        var n = data.size();
        var graphLeft = x - half_width;
        var graphRight = x + half_width;
        var totalW = graphRight - graphLeft;

        // Draw axes only if at least one axis label is enabled
        if(_propGraphXAxisLabels || _propGraphYAxisLabels) {
            dc.setColor(themeColors[fieldLbl], Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(1);
            dc.drawLine(graphLeft, y + h, graphRight, y + h);   // X axis
            dc.drawLine(graphLeft, y, graphLeft, y + h);         // Y axis
        }

        // Draw axis labels if enabled
        if(_propGraphYAxisLabels) {
            dc.setColor(themeColors[dataVal], Graphics.COLOR_TRANSPARENT);
            var maxStr = formatYAxisLabel(cachedGraphYMax);
            var minStr = formatYAxisLabel(cachedGraphYMin);
            dc.drawText(graphLeft - 2, y - 3, _fontLabel, maxStr, Graphics.TEXT_JUSTIFY_RIGHT);
            dc.drawText(graphLeft - 2, y - 3 + h - _labelHeight, _fontLabel, minStr, Graphics.TEXT_JUSTIFY_RIGHT);
        }

        if(_propGraphXAxisLabels) {
            var leftLabel = getGraphXLabel(true);
            var rightLabel = getGraphXLabel(false);
            dc.setColor(themeColors[dataVal], Graphics.COLOR_TRANSPARENT);
            dc.drawText(graphLeft, y + h + _xLabelYOffset, _fontLabel, leftLabel, Graphics.TEXT_JUSTIFY_LEFT);
            dc.drawText(graphRight, y + h + _xLabelYOffset, _fontLabel, rightLabel, Graphics.TEXT_JUSTIFY_RIGHT);
        }

        // Draw line and optional dots
        dc.setColor(themeColors[clock], Graphics.COLOR_TRANSPARENT);
        var prevX = -1;
        var prevY = -1;
        for(var i = 0; i < n; i++) {
            if(data[i] < 0) { prevX = -1; prevY = -1; continue; } // gap
            var ptX = n > 1 ? graphLeft + Math.round(i.toFloat() * totalW / (n - 1)).toNumber() : x;
            var ptY = y + h - 1 - Math.round(data[i] / scale).toNumber();
            if(ptY < y) { ptY = y; }

            if(prevX >= 0) {
                dc.drawLine(prevX, prevY, ptX, ptY);
            }
            if(_propGraphStyle == 2) {
                if(_propGraphData == 7) {
                    dc.setColor(getStressColor(data[i]), Graphics.COLOR_TRANSPARENT);
                } else {
                    dc.setColor(themeColors[dataVal], Graphics.COLOR_TRANSPARENT);
                }
                dc.fillRectangle(ptX - 1, ptY - 1, 3, 3);
                dc.setColor(themeColors[clock], Graphics.COLOR_TRANSPARENT);
            }
            prevX = ptX;
            prevY = ptY;
        }
    }

    function formatYAxisLabel(val as Float) as String {
        if (_propGraphData == 4) {
            return formatPressure(val, 4, _propPressureUnit);
        }
        if (_propGraphData == 6 && tempUnit.equals("F")) { // the history is in Celsius
            return formatTemperature(convertTemperature(val, "F"), false, "F");
        }
        return formatGraphAxisValue(val);
    }

    // Returns the X-axis label for the leftmost (isLeft=true) or rightmost point.
    // For hour-window data (2h, or 6h for pressure): formatted time; for 7-day data: abbreviated weekday.
    // Labels are cached per epoch-minute so Gregorian.info is only called once/minute.
    function getGraphXLabel(isLeft as Boolean) as String {
        refreshXLabels();
        return isLeft ? _cachedXLabelLeft : _cachedXLabelRight;
    }

    hidden function refreshXLabels() as Void {
        var nowMoment = Time.now();
        var epochMin = nowMoment.value() / 60;
        if (epochMin == _cachedXLabelEpochMin) { return; }
        _cachedXLabelEpochMin = epochMin;
        if (_propGraphData == 11 or _propGraphData == 12) {
            // Precipitation: show current time and time +8h
            var infoNow = Time.Gregorian.info(nowMoment, Time.FORMAT_SHORT);
            var target8h = nowMoment.add(new Time.Duration(8 * 3600));
            var info8h = Time.Gregorian.info(target8h, Time.FORMAT_SHORT);
            _cachedXLabelLeft = formatXLabel(infoNow.hour, infoNow.min);
            _cachedXLabelRight = formatXLabel(info8h.hour, info8h.min);
        } else if (_propGraphData >= 8) {
            var infoNow = Time.Gregorian.info(nowMoment, Time.FORMAT_SHORT);
            var target6 = nowMoment.subtract(new Time.Duration(6 * 86400));
            var info6 = Time.Gregorian.info(target6, Time.FORMAT_SHORT);
            _cachedXLabelLeft = dayName(info6.day_of_week);
            _cachedXLabelRight = dayName(infoNow.day_of_week);
        } else {
            var targetStart = nowMoment.subtract(new Time.Duration(historyWindowSecs(_propGraphData)));
            var infoNow = Time.Gregorian.info(nowMoment, Time.FORMAT_SHORT);
            var infoStart = Time.Gregorian.info(targetStart, Time.FORMAT_SHORT);
            _cachedXLabelLeft = formatXLabel(infoStart.hour, infoStart.min);
            _cachedXLabelRight = formatXLabel(infoNow.hour, infoNow.min);
        }
    }

    hidden function formatXLabel(h as Number, m as Number) as String {
        if (!_propIs24H) {
            var ampm = h >= 12 ? "P" : "A";
            h = h % 12;
            if (h == 0) { h = 12; }
            return h.toString() + ":" + m.format("%02d") + ampm;
        }
        return h.format("%02d") + ":" + m.format("%02d");
    }

    function getDataArrayByType(dataSource as Number) as Array<Number> {
        graphGoalLine = null;
        cachedGraphData2 = null;

        if(dataSource == 8 or dataSource == 9 or dataSource == 10) {
            return getDailyDataArray(dataSource);
        }
        if(dataSource == 11) {
            return getPrecipitationDataArray();
        }
        if(dataSource == 12) {
            return getPrecipitationAmountDataArray();
        }

        var twoHours = new Time.Duration(7200);
        var pressureWindow = new Time.Duration(historyWindowSecs(4));
        var iterator = null;
        var max = null;

        if(dataSource == 0) {
            if(!(Toybox.SensorHistory has :getBodyBatteryHistory)) { return []; }
            iterator = Toybox.SensorHistory.getBodyBatteryHistory({:period => twoHours, :order => Toybox.SensorHistory.ORDER_OLDEST_FIRST});
            max = 100;
        } else if(dataSource == 1) {
            if(!(Toybox.SensorHistory has :getElevationHistory)) { return []; }
            iterator = Toybox.SensorHistory.getElevationHistory({:period => twoHours, :order => Toybox.SensorHistory.ORDER_OLDEST_FIRST});
        } else if(dataSource == 2) {
            if(!(Toybox.SensorHistory has :getHeartRateHistory)) { return []; }
            iterator = Toybox.SensorHistory.getHeartRateHistory({:period => twoHours, :order => Toybox.SensorHistory.ORDER_OLDEST_FIRST});
        } else if(dataSource == 3) {
            if(!(Toybox.SensorHistory has :getOxygenSaturationHistory)) { return []; }
            iterator = Toybox.SensorHistory.getOxygenSaturationHistory({:period => twoHours, :order => Toybox.SensorHistory.ORDER_OLDEST_FIRST});
            max = 100;
        } else if(dataSource == 4) {
            if(!(Toybox.SensorHistory has :getPressureHistory)) { return []; }
            iterator = Toybox.SensorHistory.getPressureHistory({:period => pressureWindow, :order => Toybox.SensorHistory.ORDER_OLDEST_FIRST});
        } else if(dataSource == 5 or dataSource == 7) {
            if(!(Toybox.SensorHistory has :getStressHistory)) { return []; }
            iterator = Toybox.SensorHistory.getStressHistory({:period => twoHours, :order => Toybox.SensorHistory.ORDER_OLDEST_FIRST});
            max = 100;
        } else if(dataSource == 6) {
            if(!(Toybox.SensorHistory has :getTemperatureHistory)) { return []; }
            iterator = Toybox.SensorHistory.getTemperatureHistory({:period => twoHours, :order => Toybox.SensorHistory.ORDER_OLDEST_FIRST});
        }

        if(iterator == null) { return []; }
        if(max == null) { max = iterator.getMax(); }
        var min = iterator.getMin();
        if(min == null or max == null) { return []; }

        var hrMin = 0;
        if(dataSource == 2) {
            var hrProfile = UserProfile.getProfile();
            if(hrProfile != null && hrProfile.restingHeartRate != null && hrProfile.restingHeartRate > 30) {
                hrMin = hrProfile.restingHeartRate;
            }
        }

        // Set Y axis bounds for axis labels
        var yMinRaw = 0.0; // what an empty bar stands for, where that is not zero
        if(dataSource == 0) {
            cachedGraphYMin = 0.0; cachedGraphYMax = 100.0;
        } else if(dataSource == 1) {
            yMinRaw = elevationBase(min);
            cachedGraphYMin = yMinRaw;
            cachedGraphYMax = max.toFloat();
        } else if(dataSource == 4) {
            var bounds = pressureBoundsHpa(min, max);
            cachedGraphYMin = bounds[0];
            cachedGraphYMax = bounds[1];
            yMinRaw = cachedGraphYMin * 100.0f;
            max = cachedGraphYMax * 100.0f;
        } else if(dataSource == 2) {
            cachedGraphYMin = hrMin.toFloat(); cachedGraphYMax = max.toFloat();
        } else if(dataSource == 3) {
            cachedGraphYMin = 50.0; cachedGraphYMax = 100.0;
        } else if(dataSource == 5 or dataSource == 7) {
            cachedGraphYMin = 0.0; cachedGraphYMax = 100.0;
        } else if(dataSource == 6) {
            cachedGraphYMin = min.toFloat(); cachedGraphYMax = max.toFloat();
            yMinRaw = min - 1; // a degree under the coldest reading, so that it still has a bar
        }

        // Allocate one slot per display column, each covering an equal slice of the history window (2h, or 6h for pressure).
        // Anchor the right edge to the actual newest sample time rather than Time.now(), so the
        // slot mapping stays aligned even when the device clock drifts from sample timestamps.
        // secsPerSlot is integer division; for widths that don't divide the window evenly (e.g. 38) the
        // remainder is absorbed by clamping the newest samples into the last slot.
        var windowSecs = historyWindowSecs(dataSource);
        var newestMoment = iterator.getNewestSampleTime();
        var oldestMoment = iterator.getOldestSampleTime();
        var nowEpoch = Time.now().value();
        var newestEpoch = newestMoment != null ? newestMoment.value() : nowEpoch;
        var oldestEpoch = oldestMoment != null ? oldestMoment.value() : (nowEpoch - windowSecs);
        // Some simulators return getNewestSampleTime/getOldestSampleTime with swapped semantics,
        // so take whichever is actually later as the right edge of the window.
        var windowEndEpoch = newestEpoch > oldestEpoch ? newestEpoch : oldestEpoch;
        var windowStartEpoch = windowEndEpoch - windowSecs;
        if (_targetWidth <= 0) { return []; }
        var secsPerSlot = windowSecs / _targetWidth;
        if (secsPerSlot <= 0) { secsPerSlot = 1; }
        var isStress = (dataSource == 5 or dataSource == 7);
        // Every source maps a sample to (reading - base) / range * 100.
        var isHeartRate = (dataSource == 2);
        var base = 0;
        var range = max;
        if(isHeartRate) {
            base = hrMin;
            range = max - hrMin;
            if(range < 0) { range = 0; }
        } else if(dataSource == 1 or dataSource == 4 or dataSource == 6) {
            base = yMinRaw;
            range = max - yMinRaw;
        } else if(dataSource == 3) {
            base = 50.0;
            range = 50.0;
        }
        var lastSlot = _targetWidth - 1;

        // ORDER_OLDEST_FIRST: older samples write first, newer samples overwrite → newest wins per slot.
        var ret = [] as Array<Number>;
        for(var i = 0; i < _targetWidth; i++) { ret.add(-1); }

        var sample = iterator.next();
        while(sample != null) {
            var slot = (sample.when.value() - windowStartEpoch) / secsPerSlot;
            if(slot < 0) { slot = 0; }
            else if(slot > lastSlot) { slot = lastSlot; }

            var reading = sample.data;
            var normalized = -1; // stays -1 without a reading (for stress: an explicit gap)
            // Heart rate reports 0 or >= 255 when there is no reading.
            if(reading != null and (!isHeartRate or (reading != 0 and reading < 255))) {
                normalized = range != 0 ? Math.round((reading.toFloat() - base) / range * 100).toNumber() : 0;
                if(isHeartRate and normalized < 0) { normalized = 0; }
            }

            if(normalized >= 0 or isStress) {
                ret[slot] = normalized;
            }

            sample = iterator.next();
        }

        return ret;
    }

    // Daily activity graph (distance / steps / active minutes), past 6 days + today.
    hidden function getDailyDataArray(dataSource as Number) as Array<Number> {
        graphGoalLine = null;
        cachedGraphData2 = null;
        var history = ActivityMonitor.getHistory();
        var todayInfo = ActivityMonitor.getInfo();
        var rawData = [];
        var rawVigorous = [];

        if(history != null) {
            var daysAvail = history.size() < 6 ? history.size() : 6;
            for(var i = daysAvail - 1; i >= 0; i--) {
                rawData.add(getHistoryDayValue(history[i], dataSource));
                if(dataSource == 10) {
                    rawVigorous.add(history[i].activeMinutes != null ? history[i].activeMinutes.vigorous * 2 : 0);
                }
            }
        }
        rawData.add(getTodayActivityValue(todayInfo, dataSource));
        if(dataSource == 10) {
            rawVigorous.add(todayInfo.activeMinutesDay != null ? todayInfo.activeMinutesDay.vigorous * 2 : 0);
        }

        var maxVal = 0;
        for(var i = 0; i < rawData.size(); i++) {
            if(rawData[i] > maxVal) { maxVal = rawData[i]; }
        }

        cachedGraphYMin = 0.0;
        if(dataSource == 8) {
            // Distance is in cm; convert to user's distance unit for the axis label
            cachedGraphYMax = maxVal.toFloat() / (_propIsMetricDistance ? 100000.0 : 160934.4);
        } else {
            cachedGraphYMax = maxVal.toFloat();
        }

        var ret = [];
        if(maxVal > 0) {
            for(var i = 0; i < rawData.size(); i++) {
                ret.add(Math.round(rawData[i].toFloat() / maxVal * 100).toNumber());
            }
            if(dataSource == 9 and todayInfo.stepGoal != null and todayInfo.stepGoal > 0) {
                var goalNorm = Math.round(todayInfo.stepGoal.toFloat() / maxVal * 100).toNumber();
                if(goalNorm <= 100) { graphGoalLine = goalNorm; }
            }
            if(dataSource == 10) {
                var vigRet = [];
                for(var i = 0; i < rawVigorous.size(); i++) {
                    vigRet.add(Math.round(rawVigorous[i].toFloat() / maxVal * 100).toNumber());
                }
                cachedGraphData2 = vigRet;
            }
        }
        return ret;
    }

    hidden function getHistoryDayValue(dayInfo, dataSource as Number) as Number {
        if(dataSource == 8) { return dayInfo.distance != null ? dayInfo.distance : 0; }
        if(dataSource == 9) { return dayInfo.steps != null ? dayInfo.steps : 0; }
        if(dataSource == 10) { return dayInfo.activeMinutes != null ? dayInfo.activeMinutes.total : 0; }
        return 0;
    }

    hidden function getTodayActivityValue(todayInfo, dataSource as Number) as Number {
        if(dataSource == 8) { return todayInfo.distance != null ? todayInfo.distance : 0; }
        if(dataSource == 9) { return todayInfo.steps != null ? todayInfo.steps : 0; }
        if(dataSource == 10) { return todayInfo.activeMinutesDay != null ? todayInfo.activeMinutesDay.total : 0; }
        return 0;
    }

    // Precipitation probability (0–100%) for the next 8 hours from hourly forecast.
    // Works with any weather provider that stores hourly_forecast in Application.Storage.
    hidden function getPrecipitationDataArray() as Array<Number> {
        graphGoalLine = null;
        cachedGraphData2 = null;
        cachedGraphYMin = 0.0;
        cachedGraphYMax = 100.0;

        var hf_data = Application.Storage.getValue("hourly_forecast") as Array?;
        if(hf_data == null || hf_data.size() == 0) {
            return [];
        }

        var nowEpoch = Time.now().value();
        var ret = [];

        for(var i = 0; i < hf_data.size(); i++) {
            var entry = hf_data[i] as Dictionary?;
            if(entry == null) { continue; }
            var forecastTime = entry.get("forecastTime");
            if(forecastTime == null) { continue; }

            var secsAhead = (forecastTime as Number) - nowEpoch;
            if(secsAhead < -3600 or secsAhead >= 8 * 3600) { continue; }

            var pop = entry.get("precipitationChance");
            if(pop != null) {
                ret.add(pop as Number);
            } else {
                ret.add(0);
            }
        }

        return ret;
    }

    // Precipitation amount (mm) for the next 8 hours from hourly forecast.
    hidden function getPrecipitationAmountDataArray() as Array<Number> {
        graphGoalLine = null;
        cachedGraphData2 = null;
        cachedGraphYMin = 0.0;
        cachedGraphYMax = 100.0;

        var hf_data = Application.Storage.getValue("hourly_forecast") as Array?;
        if(hf_data == null || hf_data.size() == 0) { return []; }

        var nowEpoch = Time.now().value();
        var ret = [];
        var maxMm = 0.0;

        for(var i = 0; i < hf_data.size(); i++) {
            var entry = hf_data[i] as Dictionary?;
            if(entry == null) { continue; }
            var forecastTime = entry.get("forecastTime");
            if(forecastTime == null) { continue; }

            var secsAhead = (forecastTime as Number) - nowEpoch;
            if(secsAhead < -3600 or secsAhead >= 8 * 3600) { continue; }

            var amount = entry.get("precipitationAmount");
            var mm = amount != null ? (amount as Float).toFloat() : 0.0;
            ret.add(mm);
            if(mm > maxMm) { maxMm = mm; }
        }

        var normalized = [] as Array<Number>;
        if(maxMm > 0) {
            cachedGraphYMax = maxMm;
            for(var j = 0; j < ret.size(); j++) {
                normalized.add(Math.round((ret[j] as Float) / maxMm * 100).toNumber());
            }
        } else {
            for(var j = 0; j < ret.size(); j++) {
                normalized.add(0);
            }
        }

        return normalized;
    }

}

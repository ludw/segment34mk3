import Toybox.Application;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Weather;
using Toybox.Position;

(:background_excluded)
class WeatherStorage {

    var isLowMem as Boolean = false;
    hidden var _lastHfTime as Number? = null;
    hidden var _lastCcHash as Number? = null;
    hidden var _lastCcStoreTime as Number? = null;

    function initialize() {}

    function invalidate() as Void {
        _lastHfTime = null;
        _lastCcHash = null;
        _lastCcStoreTime = null;
    }

    function store() as Void {
        var cc = null;
        if (Weather has :getCurrentConditions) {
            cc = Weather.getCurrentConditions();
        }
        if (cc == null) { return; } // nothing to save yet: keep what is stored

        var now = Time.now().value();
        var sysStats = System.getSystemStats();

        if (!isLowMem && sysStats.freeMemory < 15000) {
            isLowMem = true;
            Application.Storage.setValue("hourly_forecast", []);
            _lastHfTime = null;
        } else if (isLowMem && sysStats.freeMemory > 17000) {
            isLowMem = false;
        }

        var newCcHash = _ccHash(cc);

        if (_lastCcHash == null || _lastCcHash != newCcHash || _lastCcStoreTime == null || now - _lastCcStoreTime >= 1800) {
            var cc_data = {} as Dictionary;
            if(cc.observationLocationPosition != null) {
                cc_data["observationLocationPosition"] = cc.observationLocationPosition.toDegrees();
            }
            if(cc.condition != null) { cc_data["condition"] = cc.condition; }
            if(cc.highTemperature != null) { cc_data["highTemperature"] = cc.highTemperature; }
            if(cc.lowTemperature != null) { cc_data["lowTemperature"] = cc.lowTemperature; }
            if(cc.precipitationChance != null) { cc_data["precipitationChance"] = cc.precipitationChance; }
            if(cc.relativeHumidity != null) { cc_data["relativeHumidity"] = cc.relativeHumidity; }
            if(cc.temperature != null) { cc_data["temperature"] = cc.temperature; }
            if(cc.feelsLikeTemperature != null) { cc_data["feelsLikeTemperature"] = cc.feelsLikeTemperature; }
            if(cc.windBearing != null) { cc_data["windBearing"] = cc.windBearing; }
            if(cc.windSpeed != null) { cc_data["windSpeed"] = cc.windSpeed; }
            if((cc has :uvIndex) && cc.uvIndex != null) { cc_data["uvIndex"] = cc.uvIndex; }
            if(cc.observationTime != null) { cc_data["observationTime"] = cc.observationTime.value(); }

            cc_data["timestamp"] = now;
            Application.Storage.setValue("current_conditions", cc_data);

            _lastCcHash = newCcHash;
            _lastCcStoreTime = now;
        }

        if (isLowMem) { return; }

        var hf = null;
        if (Weather has :getHourlyForecast) {
            hf = Weather.getHourlyForecast();
        }

        if (hf == null || hf.size() == 0) { return; }

        var firstForecastTime = hf[0].forecastTime.value();

        if (_lastHfTime == null || _lastHfTime != firstForecastTime) {
            var hf_data = [];
            var rf = RainForecast.isEnabled() ? new RainForecast() : null;
            var rfDecided = false;

            for(var i=0; i<hf.size(); i++) {
                var ft = hf[i].forecastTime.value();
                var pop = hf[i].precipitationChance;
                var tmp = {
                    "forecastTime" => ft,
                    "condition" => hf[i].condition,
                    "precipitationChance" => pop,
                    "temperature" => hf[i].temperature,
                    "windBearing" => hf[i].windBearing,
                    "windSpeed" => hf[i].windSpeed
                } as Dictionary;
                if((hf[i] has :uvIndex) && hf[i].uvIndex != null) { tmp["uvIndex"] = hf[i].uvIndex; }

                hf_data.add(tmp);
                if (rf != null && !rfDecided && pop != null) {
                    rfDecided = (rf as RainForecast).feed(ft, pop as Number);
                }
            }

            if (rf != null) {
                if (!rfDecided && (Weather has :getDailyForecast)) {
                    var df = Weather.getDailyForecast();
                    if (df != null) {
                        var dCount = df.size();
                        if (dCount > 4) { dCount = 4; }
                        for (var i = 0; i < dCount; i++) {
                            var d = df[i];
                            if (d != null && (d has :forecastTime) && d.forecastTime != null && d.precipitationChance != null) {
                                if ((rf as RainForecast).feed(d.forecastTime.value() + 43200, d.precipitationChance as Number)) {
                                    break;
                                }
                            }
                        }
                    }
                }
                var rfRes = (rf as RainForecast).result();
                if (rfRes != null) {
                    Application.Storage.setValue("rain_forecast", rfRes);
                }
            }

            Application.Storage.setValue("hourly_forecast", hf_data);
            _lastHfTime = firstForecastTime;
        }
    }

    function read() as StoredWeather {
        var ret = new StoredWeather();
        var now = Time.now().value();
        var cc_data = Application.Storage.getValue("current_conditions") as Dictionary<String, Application.PropertyValueType>?;
        if(cc_data == null) { return ret; }

        var ccTimestamp = cc_data.get("timestamp") as Number?;
        if (ccTimestamp == null) { return ret; }
        var data_age_s = now - ccTimestamp;
        var pos = cc_data.get("observationLocationPosition") as Array?;
        if (pos != null) {
            ret.observationLocationPosition = new Position.Location({:latitude => pos[0], :longitude => pos[1], :format => :degrees});
        }
        var hf_data = Application.Storage.getValue("hourly_forecast") as Array?;

        // Current conditions are valid for at least 1 hour (Garmin path), or until the
        // first forecast slot starts — whichever is later. For OWM the first slot is always
        // in the future (~3h boundary), so this covers the gap without regressing Garmin.
        var ccValidUntil = ccTimestamp + 3600;
        if (hf_data != null && hf_data.size() > 0) {
            var firstForecastTime = hf_data[0].get("forecastTime") as Number?;
            if (firstForecastTime != null && firstForecastTime > ccValidUntil) { ccValidUntil = firstForecastTime; }
        }
        if(data_age_s >= 0 and now < ccValidUntil) {
            ret.condition = cc_data.get("condition") as Number;
            ret.highTemperature = cc_data.get("highTemperature") as Number;
            ret.lowTemperature = cc_data.get("lowTemperature") as Number;
            ret.precipitationChance = cc_data.get("precipitationChance") as Number;
            ret.relativeHumidity = cc_data.get("relativeHumidity") as Number;
            ret.temperature = cc_data.get("temperature") as Number;
            ret.feelsLikeTemperature = cc_data.get("feelsLikeTemperature") as Float;
            ret.windBearing = cc_data.get("windBearing") as Number;
            ret.windSpeed = cc_data.get("windSpeed") as Float;
            ret.windGust = cc_data.get("windGust") as Float;
            ret.precipitationAmount = cc_data.get("precipitationAmount") as Float;
            ret.uvIndex = cc_data.get("uvIndex") as Float;
            ret.cityName = cc_data.get("cityName") as String?;
            var obsTime = cc_data.get("observationTime");
            if (obsTime == null) { obsTime = ccTimestamp; }
            ret.observationTimestamp = obsTime as Number;
            // OWM only includes windGust and precipitationAmount "where available" in
            // current conditions. Fill gaps from the nearest forecast entry.
            if (hf_data != null && (ret.windGust == null || ret.precipitationAmount == null)) {
                var nearestEntry = _nearestEntry(hf_data, now);
                if (nearestEntry != null) {
                    if (ret.windGust == null) { ret.windGust = nearestEntry.get("windGust") as Float; }
                    if (ret.precipitationAmount == null) { ret.precipitationAmount = nearestEntry.get("precipitationAmount") as Float; }
                }
            }
        } else {
            if(hf_data == null) { return ret; }
            // Find the most recently passed slot. When now >= firstForecastTime there is
            // always at least one past entry, so no nearest-future fallback is needed.
            var bestEntry = null;
            var bestAge = 86401;
            for(var i=0; i<hf_data.size(); i++) {
                var ft = hf_data[i].get("forecastTime") as Number?;
                if (ft == null) { continue; }
                var forecast_age = now - ft;
                if(forecast_age < 0) { break; } // oldest first: the rest are in the future too
                if(forecast_age < bestAge) {
                    bestAge = forecast_age;
                    bestEntry = hf_data[i];
                }
            }
            if(bestEntry != null) {
                ret.condition = bestEntry.get("condition") as Number;
                ret.temperature = bestEntry.get("temperature") as Number;
                ret.precipitationChance = bestEntry.get("precipitationChance") as Number;
                ret.windBearing = bestEntry.get("windBearing") as Number;
                ret.windSpeed = bestEntry.get("windSpeed") as Float;
                ret.windGust = bestEntry.get("windGust") as Float;
                ret.precipitationAmount = bestEntry.get("precipitationAmount") as Float;
                // Forecast entries lack feelsLike/humidity/high/low/cityName — use last known values.
                ret.feelsLikeTemperature = cc_data.get("feelsLikeTemperature") as Float;
                ret.relativeHumidity = cc_data.get("relativeHumidity") as Number;
                ret.highTemperature = cc_data.get("highTemperature") as Number;
                ret.lowTemperature = cc_data.get("lowTemperature") as Number;
                var bestUv = bestEntry.get("uvIndex");
                ret.uvIndex = (bestUv != null ? bestUv : cc_data.get("uvIndex")) as Float;
                ret.cityName = cc_data.get("cityName") as String?;
                var obsTime2 = cc_data.get("observationTime");
                if (obsTime2 == null) { obsTime2 = ccTimestamp; }
                ret.observationTimestamp = obsTime2 as Number;
            }
        }

        return ret;
    }

    // Forecast entry closest in time to now, past or future. Every provider stores the
    // forecast oldest first, so the search can stop once the distance starts growing.
    hidden function _nearestEntry(hf_data as Array, now as Number) as Dictionary? {
        var nearest = null as Dictionary?;
        var nearestDist = 2147483647;
        var count = hf_data.size();
        for (var i = 0; i < count; i++) {
            var ft = hf_data[i].get("forecastTime") as Number?;
            if (ft == null) { continue; }
            var diff = now - ft;
            if (diff < 0) { diff = -diff; }
            if (diff < nearestDist) {
                nearestDist = diff;
                nearest = hf_data[i];
            } else if (diff > nearestDist) {
                break;
            }
        }
        return nearest;
    }

    hidden function _ccHash(cc) as Number {
        var h = 17;
        var t = (cc.temperature != null) ? cc.temperature.toNumber() : -127;
        h = 31 * h + t;
        var c = (cc.condition != null) ? cc.condition : -1;
        h = 31 * h + c;
        var w = (cc.windSpeed != null) ? cc.windSpeed.toNumber() : -1;
        h = 31 * h + w;
        var b = (cc.windBearing != null) ? cc.windBearing : -1;
        h = 31 * h + b;
        var p = (cc.precipitationChance != null) ? cc.precipitationChance : -1;
        h = 31 * h + p;
        var hi = (cc.highTemperature != null) ? cc.highTemperature.toNumber() : -127;
        h = 31 * h + hi;
        var lo = (cc.lowTemperature != null) ? cc.lowTemperature.toNumber() : -127;
        h = 31 * h + lo;
        var obs = (cc.observationTime != null) ? cc.observationTime.value() : 0;
        h = 31 * h + obs;

        return h;
    }
}

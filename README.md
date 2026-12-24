# Segment34 Mk3
A watchface for Garmin watches with a 34 Segment display

![Screenshot of the watchface](screenshot.png "Screenshot")

The watchface features the following:

- Time displayed with a 34 segment display
- Phase of the moon with graphic display
- Heartrate or Respiration rate
- Weather (conditions, temperature and windspeed)
- Sunrise/Sunset
- Date
- Notification count
- Configurable: Active minutes / Distance / Floors / Time to Recovery / VO2 Max
- Configurable: Steps / Calories / Distance
- Battery days remaining (or percentage on some watches)
- Always on mode
- Settings in the Garmin app


## Frequently Asked Questions
https://github.com/ludw/segment34mk3/blob/main/FAQ.md

## IQ Store Listing
https://apps.garmin.com/apps/7f69a012-cfba-4519-879c-92fc556e0644

## Buy me a coffee (if you want to)
[![ko-fi](https://ko-fi.com/img/githubbutton_sm.svg)](https://ko-fi.com/M4M51A1RGV)

## Contributing (code)
This is more of a hobby project than an actively maintained project, I have limited time to review and respond to issues so response time can be long.

If you want to contribute code to this repository, please start by opening an issue and explaining what you have in mind and why. If I think it sounds like a good idea I can add you to contributors and let you open a PR. 

As memory is very limited on a watchface (especially on older devices) new features must meet a high bar:
- Useful for a large number of users
- Implemented in a performant and memory efficient manner
- Not in the way for existing users, if it changes how it looks it should probably be optional
- Fits in well with the aesthetics of the watch face

For refactorings and optimizations keep in mind that:
- I value my own understanding of the codebase, refactorings reduce this understanding and must outweigh the loss in other benefits
- Optimizations must include profiler results and memory useage
- Both optimizations and refactorings require significant testing across all supported devices

## Code Structure

### Source files (`source/`)

| File | Purpose |
|---|---|
| `Segment34App.mc` | App entry point; schedules background temporal events for OWM polling |
| `Segment34View.mc` | Core watchface rendering: update cycle, draw chain, layout, and settings |
| `Segment34WatchFaceDelegate.mc` | Handles touch/press input and routes actions to the view |
| `Segment34ServiceDelegate.mc` | Background service; triggers an OWM fetch on each temporal event |
| `OpenWeatherService.mc` | HTTP requests to OpenWeatherMap API (runs in background context) |
| `OpenWeatherServiceTest.mc` | Unit tests for OWM weather code → Garmin condition mapping |
| `DataHelper.mc` | Activity data and complications: steps, calories, heart rate, battery, etc. |
| `ValueResolver.mc` | Resolves configurable field type codes to display strings and labels |
| `WeatherDisplayHelper.mc` | Formats weather data for display (conditions, temperature, wind) |
| `WeatherStorage.mc` | Reads and writes weather cache to `Application.Storage` |
| `StoredWeather.mc` | Data class representing a weather snapshot |
| `ThemeManager.mc` | Computes the active color theme based on settings and time of day |
| `GraphRenderer.mc` | Histogram and line graph rendering (steps, calories, heart rate, etc.) |
| `SunCalc.mc` | Sunrise, sunset, dawn, and dusk calculations |
| `DateTimeUtils.mc` | Date and time utility functions |
| `FormatUtils.mc` | Number and string formatting helpers |

### Resources

| Path | Contents |
|---|---|
| `resources/strings/strings.xml` | English strings — source of truth for all user-visible text |
| `resources/settings/properties.xml` | Settings property definitions (types, defaults) |
| `resources/settings/settings.xml` | Settings UI layout shown in the Garmin app |
| `resources/fonts/` | Custom bitmap fonts: segment clock displays, icons, moon phase, labels |
| `resources/drawables/` | Images and drawable definitions (launcher icon, AOD overlays) |
| `resources-{deu,fre,ita,pol,spa,swe}/` | Translated strings for 6 languages; must stay in sync with English |

## Things people have asked for (may or may not be implemented)
- Weather data in the grafs like precipitation over 12h
- Weekly elevation climb

## Change log
3.2
- Lower CPU usage
- Pressure graph scale follows the readings, so that changes are easier to see
- Temperature graph bars start just below the coldest reading
- Resting heart rate shows your measured average instead of the value set in your profile
- Temperatures, UV index and rain chance are rounded instead of cut off, and Fahrenheit is more accurate
- Fixed wrong weather conditions with Open-Meteo and OpenWeatherMap (freezing rain showed as tornado)
- Fixed Open-Meteo daily high/low using the wrong hours
- Fixed civil dawn/dusk and golden hour south of the equator
- Fixed overlap between seconds and the fields next to them
- Fixed missing time on MIP screens with the outline only clock style
- Fixed graph issues with hour labels, temperatures in Fahrenheit and readings below or near zero
- Fixed side bars going past the limit line
- Fixed steps below 1000 showing as 0K, and negative solar intensity
- Fixed monthly run distance, negative timezone offsets and the second bottom field on Venu X1
- Fixed some crashes, missing sleep labels and spelling mistakes

3.1
- Support for Enduro 4, Marq gen3 and Approach S72
- Support for 240x240 devices Fenix 7s and Fenix 7s pro thanks to aliasadrashid
- Pressure trend over 6h instead of 2h
- Weather field to show when it will start/stop raining (thanks Ondrej for the idea)
- Bug fixes

3.0
- Fenix 9 series support
- Sleep score as option
- Moon phase precision should be better now
- Fixed margin issue between seconds and nofication fields in some cases

2.1
- Option to show a small graph instead of the bottom 5 digit field
- Precipitation chance or amount next 8h as graph
- Option for max UV index next 8h
- Toggle for UV index for clear sky or incl cloud coverage

2.0
- Option for a narrow ":" separating hours and min
- Icon for Phone connected
- Support for Forerunner 70, 170 and 170 Music.

1.7
- Larger icons on high res screens
- Value for Golden hour
- Value for Moon illumination % (approximate)
- Fixed crash

1.6
- Fixed issue where graph axises are shown when they shouldn't be
- Fixed issue with icons overlapping bottom fields
- New value: Next dawn/dusk
- Fixed some crashes
- Removed Experimental battery optimization (didn't work as expected)

1.5
- Adjusted graph rendering to fit a little bit better
- X and Y axis labels can be toggled individually

v1.4
- Open Meteo added as weather source
- Fixed some crashes

v1.2
- Experimental battery saving mode (off by default)
- Some adjustments to the graph rendering

v1.11
- Big refactoring of the code, let me know if you spot any new issues
- Fix for gusts and precipitation amount
- New options to show line graph instead of histogram

v0.10
- Training status as icon
- Wind gusts, last weather update and precipitation amount
- Option for update frequency for OWM
- VO2 MAX trend arrow (takes a few weeks before it shows up)
- More options for some fields (notification & seconds field, bottom 5 digit fields)

v0.9
- Active minutes histogram show both vigorous and moderate minutes
- Fixed issue with labels for monthly run distance
- Fixed issue with weather data cache causing some fields to be blank after an hour without connection
- Notifications icon with or without notification count

v0.8
- More adjustments to 7 segment font
- Separate 24h/12h setting for alt timezone
- Steps/Distance/active minutes in histogram
- Monthly run distance (both rolling 28 days and actual month)
- Side bar width setting: Narrow (default) or Wide (double width)
- Limit Bar Height setting: caps bars to fit within the round screen, with an indicator line at maximum height
- Counter value that reset every midnight and can be increased/decreased with longpress actions
- Stress in histogram should now show unmeasurable periods as gaps

v0.7
- Fix for font errors

v0.6
- Steps in small fields behaves a bit better
- Outline for 17 segment (rounded) fixed
- 7 Segment font slightly adjusted
- 17 Segment font slightly adusted

v0.5
- Fixed issue with High / Low temp via OWM
- Fixed issue with seconds clipping in always active mode with large font
- Fixed issue with battery bar going outside outline
- More options for bottom 5 field, incl next sun event
- Dawn / Dusk as option (calculated)
- Seconds field can be configured to show something else
- Shortened weather conditions as an alternative

v0.4
- Font style options for bottom fields
- More options for bottom field layout
- Adjustment in pink color theme
- Yellow on Blue color theme replaced with Orange on
- AM/PM on by default for 12h time
- Option for histogram size
- New clock overlay option: scanlines in AOD

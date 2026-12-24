# What we know about CPU use

Add to this when something is measured, or tried and dropped. Figures are from SDK 9.3.1.

## Do not retry

**Redrawing only the seconds while the watch is awake.** It looks like the largest saving, since
4 of 5 awake updates change nothing else, and it works in the simulator. It does **not** work on
real watches (tried by the maintainer). Every `onUpdate` has to draw the whole screen.

## Where the time goes

- Drawing dominates. In the simulator profiler on a fenix 7, `drawText` (24 calls per update, 11 of
  them from `drawDataField`) is about two thirds of the time in an update and `dc.clear` about 15%.
- In Watchface Diagnostics, a full update on a fenix 7 is about 150 ms, of which graphics (61 ms) and
  display (54 ms) do not depend on how the app computes its values. A seconds-only partial update is
  about 4 ms.
- So a large cut in code execution is a small cut in total CPU. Say which of the two a percentage is.
- While awake, with the default update frequency of 5 s, 4 of 5 `onUpdate` calls only draw.

## What paid off

From [the first optimisation round](https://github.com/ludw/segment34mk3/pull/21):

- **`switch` is slow.** It compiles to one `equals()` call per case, in order. `==` is a single cheap
  instruction. On hot paths use `if` chains, split by number range when there are many cases.
  This also made the code smaller (about 0.8 kB).
- Work out loop-invariant values before a loop (graph bars and samples).
- Native calls cost much more than bytecode: read the seconds with `System.getClockTime()`, not a
  Gregorian date; fetch current conditions once.
- Do not reset a cache that is already keyed on its input.
- All three weather providers store the forecast oldest first. `WeatherStorage` now relies on it.

## Not yet tried

- `onExitSleep` and `onEnterSleep` set `lastSlowUpdate = null`, so weather is re-read on every wrist
  raise. Dropping that trades up to 60 s of staleness for less work.
- Fewer `drawText` calls for the same pixels.
- Unexplained: with `--diag minute`, diagnostics report seconds of graphics time (7.1 s before the
  first round, 5.4 s after). Find out what that is before trusting minute-update totals.

## Baseline

`count.py`, per hour:

| Scenario | Instructions, `cba20c1` | Instructions, after round 1 | API calls, `cba20c1` | API calls, after round 1 |
|---|---|---|---|---|
| `mip-default` | 537534 | 369144 | 41466 | 16182 |
| `mip-loaded` | 3044354 | 2594522 | 225104 | 181736 |
| `amoled-default` | 228636 | 179904 | 13662 | 8310 |
| `amoled-variant` | 660774 | 450888 | 56208 | 21408 |

Watchface Diagnostics, fenix 7 default settings, microseconds:

| `--diag` mode | Execution, `cba20c1` | Execution, after round 1 | Total, `cba20c1` | Total, after round 1 |
|---|---|---|---|---|
| `full` | 37604 | 28061 | 153091 | 143549 |
| `minute` | 51466 | 37685 | 7246955 (unexplained, see above) | 5463172 (unexplained) |
| `seconds` | 936 | 893 | 4197 | 4154 |

## Measuring without fooling yourself

- Instruction counts are not time. Use them to find waste and to compare two builds.
- Profiler times are those of the host machine and vary by about 10%. Alternate old and new runs.
- Diagnostics only time `onPartialUpdate`, so only MIP watches in low power mode. They read zero
  until the app has run for about a minute, or if the display mode did not switch.
- `sim.sh` switches display mode with keystrokes in the Settings menu. If the simulator's menu
  changes, check with `sim.sh shot`.
- The simulator keeps app settings between runs. `sim.sh load` deletes them.
- Java ignores `$HOME`; the device folder is found through `-Duser.home`.
- Parallel builds sometimes crash or report errors such as undefined symbols that are not real.
  `build.sh` retries those alone.
- `monkey.jungle` names every device, so the compiler needs a definition of each to build any.

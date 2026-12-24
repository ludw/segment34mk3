# Profiling the watchface

Tools for CPU work: count what the code does, prove a change draws the same thing, and run the
Connect IQ simulator without a screen. Read [LEARNINGS.md](LEARNINGS.md) before optimising.

## Setup

On Linux (including a fresh cloud container):

```bash
tools/profiling/setup.sh fenix7.zip fenix847mm.zip
```

This installs the simulator's packages, downloads the SDK, creates a throwaway developer key and
stores everything in `~/.ciq-profiling` (`CIQ_WORK` changes the place). It needs
`developer.garmin.com` to be reachable.

The zips are device folders from the SDK Manager on your own computer (`ConnectIQ/Devices/<id>/`).
They need a Garmin login, so the script cannot fetch them, and they must not be committed. Without
them everything except `sim.sh` still works: `setup.sh` writes compile-only definitions from the
device table inside the SDK.

On macOS, skip `setup.sh` and point the scripts at your own SDK and key. `build.sh` and the Python
tools should work (only tried on Linux); `sim.sh` is Linux only.

```bash
export SDK="$HOME/Library/Application Support/Garmin/ConnectIQ/Sdks/<version>"
export DEV_KEY=/path/to/developer_key.der
```

## A typical round

```bash
P=tools/profiling
$P/build.sh /tmp/old --ref origin/main        # before
$P/build.sh /tmp/new                          # after (working tree)

python3 $P/count.py /tmp/new --against /tmp/old --top 15   # did it help, and what costs most?
python3 $P/compare.py /tmp/old /tmp/new                    # does it still draw the same?
python3 $P/changed_lines.py /tmp/old /tmp/new              # did that test reach the new code?
```

Then check on Garmin's own VM:

```bash
$P/build.sh /tmp/test --test
$P/sim.sh test /tmp/test/fenix7.prg fenix7
$P/sim.sh test /tmp/test/fenix847mm.prg fenix847mm

$P/build.sh /tmp/diag-full --diag full fenix7          # also: seconds, minute
$P/sim.sh diag /tmp/diag-full/fenix7.prg fenix7 /tmp/full.png

$P/sim.sh stop
$P/build.sh /tmp/all --all --release                   # every device; takes minutes
```

For time per function (host machine time, noisy):

```bash
$P/build.sh /tmp/prof --profile fenix7
$P/sim.sh profile /tmp/prof/fenix7.prg fenix7 100 /tmp/run.PRF
python3 $P/analyze_prf.py /tmp/run.PRF /tmp/prof/fenix7.prg --natives
```

## What is here

| File | Purpose |
|---|---|
| `setup.sh`, `env.sh`, `gen_devices.py` | Install; shared paths; compile-only device definitions |
| `build.sh`, `patch_diag.py` | Build a tree or git ref, plus the test, profiler and diagnostics variants |
| `sim.sh` | Headless simulator: load, unit tests, screenshot, low power, diagnostics, profiler |
| `count.py` | Instructions and API calls in four scenarios |
| `compare.py` | Random settings and sensor states: every draw call of two builds must match |
| `compare_fields.py` | The same for `ValueResolver`, for every field type code |
| `changed_lines.py` | Which changed lines `compare.py` never executed |
| `analyze_prf.py`, `prf.py` | Read the simulator's profiler log |
| `vm.py`, `prg.py`, `toybox.py` | Bytecode interpreter, `.prg` loader, stand-ins for the Toybox API |

## The four scenarios

Two watches, each on defaults and on a variant chosen to reach other code. They are defined in
`count.py` (`SCENARIOS`).

| Name | Watch | What it exercises |
|---|---|---|
| `mip-default` | fenix 7 (260x260 MIP) | The default face |
| `mip-loaded` | fenix 7 | Graphs, OpenWeatherMap data, always-on seconds, notifications, night theme, high-numbered field types |
| `amoled-default` | fenix 8 47mm (454x454) | The default face and always-on display |
| `amoled-variant` | fenix 8 47mm | Outline clock, small font, custom theme, patterned AOD, other fields |

The `hour` column is 6 wrist raises of 8 seconds plus 60 sleeping minutes. That mix is an
assumption: change `GLANCES_PER_HOUR` and `GLANCE_SECONDS` if yours differs.

## Limits of the interpreter

It runs the real compiled `.prg`, but the Toybox API is mocked and it counts work, not time.

- A new API shows up as `KeyError: <Module> has no <name>`: add it to `toybox.py`.
- New settings are randomised by `compare.py` automatically; new type codes beyond the range in
  `compare_fields.py` are not.
- `compare.py` shows two builds agree with each other under the mocks, not that either is right.
  Unit tests in the simulator and a look at a real watch are still needed.

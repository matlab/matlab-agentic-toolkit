# TI .cfg Rules for the Narrow Fixes

The commands `proposeCfgFix` may change, TI's limits on them, and the values that depend on them, per SDK family. Use this to explain a fix, a choice, or a refusal. It is not a guide to writing a `.cfg` from scratch: for anything not listed here, point to a shipped file for the board, or to where TI's own files come from: TI's mmWave Demo Visualizer on mmWave SDK 3.6 and MCU+ SDK boards (close the Demo Visualizer tab and TI Cloud Agent before returning to MATLAB: they hold the data port), the example configuration files in the MMWAVE-L-SDK demo's profiles folder on low-power boards.

In the tables, "SDK 3.6 guide" is TI's mmWave SDK 3.6 user guide (CLI table, pp. 19-36), "MCU+ guide" the mmWave MCU+ SDK 4.7 user guide (section 3.7, pp. 20-36), and "low-power guide" the xWRLx432 Motion/Presence Detection Demo tuning guide (section 3, pp. 32-68). The band edges are from TI's mmWaveLink `rlProfileCfg_t` reference: 77 GHz devices 76-81 GHz, 60 GHz devices 57-64 GHz.

The 33.3 ms minimum frame period comes from the support package's frame-period warning, not from TI's guides. The 50% duty rule is TI's.

## Field order of `frameCfg`

| Family | Boards | `frameCfg` values, in order |
|---|---|---|
| SDK 3.6 | xWR6843ISK, xWR6843AOPEVM, xWR1843BOOST, AWR1843AOPEVM, xWR1642BOOST | chirp start, chirp end, loops, frames (0 = continuous), **frame period (ms)**, trigger (1), trigger delay |
| MCU+ SDK | AWR2944EVM, AWR2x44P EVMs (P, ECO, LC) | chirp start, chirp end, loops, frames, **ADC samples**, frame period (ms), trigger (1), trigger delay |
| Low-power SDK | xWRL6432BOOST, xWRL1432BOOST | chirps per burst, chirps accumulated, burst period (us), bursts per frame, **frame period (ms)**, frames (always 0) |

`proposeCfgFix` never assumes these positions: it asks the support package's parser which value sets each field.

## What each fix changes, by family

| Fix | SDK 3.6 | MCU+ SDK TDM | MCU+ SDK DDM | Low-power SDK |
|---|---|---|---|---|
| Detection range limit | `cfarFovCfg <sf> 0 <min m> <max m>` (range line; the Doppler line is separate): set to 0 m and the file's maximum range | same | **none** (TDM-only command) | `rangeSelCfg <min m> <max m>` |
| Azimuth limits | `aoaFovCfg <sf> <minAz> <maxAz> <minEl> <maxEl>` (degrees) | same | **not changed**: the guide lists it for TDM only, although TI's shipped DDM files carry it | `aoaFovCfg <minAz> <maxAz> <minEl> <maxEl>` |
| Static objects | `clutterRemoval <sf> 0/1` | same | **none** | `clutterRemoval 0/1`: TI says it "must always be set to 1"; **never turned off** |
| Fewer loops | `frameCfg` loops | same | same | not offered (the low-power demo supports two burst layouts only) |
| Fewer ADC samples | `profileCfg` samples | `profileCfg` **and** `frameCfg` samples, together | same | `chirpComnCfg` samples (power of 2) |
| Longer frame period | `frameCfg` period | same | same | `frameCfg` period (ms) |
| Later ramp end | `profileCfg` ramp end time (us) | same | same | not offered (the window check does not run on low-power files) |

TI gives no numeric bounds for the range and angle limits, only the units. So the range limit is never set beyond the file's maximum range (from the support package's parse), and the azimuth limits never go wider than the widest limit in the board's shipped files, whose limits follow each board's antenna coverage.

## Rules every fix keeps

The low-power idle and minor-motion rules cannot be broken by the fixes offered there (a longer frame period, or fewer samples); the others are checked on every candidate.

| Rule | Applies to | Source |
|---|---|---|
| Loops at least 4 | SDK 3.6, MCU+ | both SDK guides |
| Loops a multiple of 4 | SDK 3.6 xwr16xx / xwr68xx demos (Doppler on the DSP) | SDK 3.6 guide |
| Loops at most 255 | SDK 3.6, MCU+ | both guides; the parser rejects more |
| Active chirp time at most 50% of the frame period, with time left for the UART output (a file already above it is not made worse) | SDK 3.6, MCU+ TDM | both guides; TI ships MCU+ DDM raw-data files above it, so not on DDM |
| At least 135 us idle between frames; chirping and processing fit in one frame | low-power | low-power guide |
| 2 x (CFAR window + guard) < range bins (and < Doppler bins for the Doppler CFAR) | all | all three guides |
| DC calibration averaging count (`calibDcRangeSig`) a power of 2 and larger than the Doppler bins, when enabled | SDK 3.6, MCU+ TDM | both guides |
| CQ monitor slice sizes at most the ADC samples | SDK 3.6 | SDK 3.6 guide |
| ADC samples a power of 2; a multiple of 4 with DCA1000 logging | low-power | low-power guide |
| Minor-motion block (frames x chirps) a power of 2 | low-power | low-power guide |
| ADC sampling (start time + samples / sample rate) ends before the ramp ends | SDK 3.6, MCU+ | both guides (sampling time = samples / rate) |
| The chirp stays in band: start + slope x ramp end <= 64 GHz (60 GHz parts) or 81 GHz (77 GHz parts) | SDK 3.6, MCU+ | mmWaveLink API reference |
| Radar cube fits the silicon variant's memory | AWR2x44P | the support package's budget; TI gives no numbers ("out of memory... demo will reject") |

Every candidate is also run through the board's own offline checks on a scratch copy. It is accepted only when the diagnosed problem is gone and no Confirmed or Likely problem is new.

## Guided edit (`Edit`)

For a change the user asks for that no listed fix covers. All-or-nothing: one refused change means nothing is proposed.

| | Settings |
|---|---|
| Allowed | `profileCfg` start frequency, idle time, ADC start, ramp end, slope, samples, sample rate; `chirpCfg` start/end index and TX mask, or removing a chirp line; `frameCfg` chirp range, loops, frames, samples, period; `channelCfg` TX/RX masks (SDK 3.6 and MCU+ TDM files only); `cfarFovCfg`, `aoaFovCfg`, `rangeSelCfg`, `clutterRemoval`; the `guiMonitor` output flags, 0 or 1, by the parser's names: `LogMagnitudeRange` (range profile; `RangeProfile` is accepted), `NoiseProfile`, `RangeAngleHeatMap` (`RangeAzimuthHeatMap` accepted), `RangeDopplerHeatMap`, `StatsInfo` (SDK 3.6 and MCU+ files; never `Detections`). Low-power files: frame period and detection settings only (no output changes). Masks and sample rate only through the guided edit |
| Never | Outside what the Allowed row lists for each file type: the settings in "Never changed" below, the chain commands, `adcCfg`, `adcbufCfg`, `antGeometryCfg`, the low-power chirp commands, chirp variations (TI tested them at 0 only), RX gain (the value packs the gain with other bits), masks on DDM or low-power files, chirp TX masks or chirp removal on DDM files, removing anything but a chirp line, unrecognized commands |

**TI's 50% chirp guide and the 33.3 ms recommendation are a stated risk in a guided edit**: the edit is proposed with `StatedRisk` and a Note to test it with a long watch and a restart. Chirps longer than the whole frame are refused. The listed fixes keep their rules.

Rules checked on the changed file, besides "Rules every fix keeps":
- The chirp stays in the band and under the slope limit: 76-81 GHz and 100 MHz/us, or 57-64 GHz and 250 MHz/us (mmWaveLink `rlProfileCfg_t`). A sweep the original already has does not count against it.
- The TX and RX masks must be an exact pair one of the board's shipped files uses (otherwise angles can be wrong while the offline checks pass); the sample rate stays within what the shipped files use; no sample-rate change in the low-power ADC mode.
- Each chirp's TX mask is within the enabled TX (equal on DDM); the frame's chirps have chirp lines, each uses one TX or all use the same, and together they use exactly the enabled TX.
- ADC samples per chirp (SDK 3.6 and MCU+): a whole number, at least 64 (TI's demos), at most what the device takes for the enabled receivers (1024 with 4 RX, from TI's mmWaveLink limits); a count that isn't a multiple of 16 is snapped to the nearest one (this troubleshooter's policy, as TI's shipped files use). On MCU+ files the profile and frame values must match (the troubleshooter's rule: every shipped file keeps them equal). A Note states when the range FFT grows (more range bins and memory) and that more samples raise the DCA1000 data rate. Low-power files keep their power-of-2 rule.
- Low-power files: at least 135 us after the bursts.
- The detection range limit stays within the maximum range, the azimuth within the widest the shipped files use, the elevation within -90 to 90 degrees, and the speed limits within the maximum speed; each limit pair is given lower first.
- When a chirp line is removed, the later chirp lines are renumbered and the frame's chirp range moves with them (a required dependent change).

A required dependent change (`DependentChanges`, `Required=true`) is the user's decision: ask it as a choice ("Interaction tiers" in domain-diagnostics.md), then call again with it added. A mask change needs a board reboot (TI).

## Never changed

Except through the guided edit, within its limits: `channelCfg` masks and the sample rate.

| Setting | Why |
|---|---|
| `channelCfg`, `adcCfg`, `lowPower`, `dfeDataOutputMode` | TI: a change needs a board reboot, and they define the antenna and ADC setup |
| The sample rate (`digOutSampleRate`) | It sets the maximum range and is tied to the `lowPower` ADC mode |
| Antenna masks, interleave, `ddmPhaseShiftAntOrder`, the chain | They depend on the board's antenna layout and processing chain |
| TX power, phase shifter, calibration values (`compRangeBiasAndRxChanPhase`, `antennaCalibParams`, `factoryCalibCfg`) | Board-specific or tested at 0 only |
| DDM compression (`compressionCfg`) | TI: mandatory and must stay enabled |

## After the fix

- **AWR2x44P boards** accept no new configuration while running (MCU+ SDK guide p. 31, `sensorStart`: "sensor reconfiguration is not possible"). Reset the board before using the fixed file.
- **Low-power boards** with `lowPowerCfg 1` do not support `sensorStop`. Power-cycle them to load a new file.
- **Other boards:** the support package stops the sensor and reconfigures. A short frame period (below 33.3 ms) can still leave the board needing a reset after a stop.

----
Copyright 2026 The MathWorks, Inc.
----

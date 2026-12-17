---
name: matlab-receive-gnss-signal
description: >
  Receive a GNSS (Global Navigation Satellite System) signal in MATLAB from raw
  I/Q samples (complex baseband or real IF, captured or simulated): acquisition,
  carrier and code tracking (PLL, FLL, DLL), bit synchronization, frame
  synchronization, navigation-message decoding, pseudorange computation and a
  position fix. Covers GPS L1 C/A, Galileo E1B, NavIC L5/S, NavIC L1-SPS and
  QZSS L1C/A and L1C/B using gnssSignalAcquirer, gnssSignalTracker,
  gnssFrameSynchronizer and the shipping example helpers. Use when the user
  wants to acquire or track GPS/Galileo/NavIC/QZSS satellites in I/Q samples,
  check tracking-loop lock, decode GPS/QZSS LNAV, Galileo I/NAV or NavIC
  ephemeris from a signal, or build a software-defined GNSS receiver. Triggers
  on: GNSS signal acquisition, tracking, code phase, Doppler, bit sync, frame
  sync, navigation decode, I/Q capture, software-defined receiver. Not for
  RINEX observation files or positions from pseudoranges a receiver already
  measured (use matlab-compute-gnss-position).
license: https://www.mathworks.com/content/dam/mathworks/license/pmrl/license.md
metadata:
  author: MathWorks
  version: "1.0"
---

# Receive a GNSS Signal

Process GNSS I/Q samples step by step into satellite detections, tracked
carrier and code, decoded ephemeris, pseudoranges and a position fix, using the
built-in Satellite Communications Toolbox receiver objects where they exist and
the shipping example helpers where they do not.

## When to Use

- Acquiring GPS, Galileo, NavIC or QZSS satellites in captured or simulated I/Q samples
- Tracking detected satellites and judging whether each loop stayed in lock
- Bit and frame synchronization and decoding GPS and QZSS LNAV, Galileo I/NAV or
  NavIC navigation data
- Computing pseudoranges and a position fix from the signal itself
- Reproducing or extending the MathWorks end-to-end GNSS receiver examples

## When NOT to Use

- Generating a GNSS test waveform or channel: use `matlab-generate-gnss-waveform`
- The receiver already gave you pseudoranges (RINEX `.obs`/`.rnx` observation
  files, receiver logs): use `matlab-compute-gnss-position`. This skill starts
  from I/Q samples.
- BeiDou or GLONASS signals (no receiver objects), or position fixes
  from GPS L1C/L2C/L5 or Galileo E5 (signal-level acquire and track only, if the
  built-in type supports them)
- Combined multi-constellation position fixes, carrier-phase RTK/PPP, IMU fusion
- Driving SDR hardware to capture the signal: use the USRP capture skills
  (`matlab-detect-capture-usrp`, `matlab-transmit-capture-usrp`), then process the
  capture here

## Workflow

```
Step 0: Establish the input and the goal  →  STOP: state the plan
Step 1: Choose the receiver objects for the signal type
Step 2: Acquisition  — detect satellites, coarse Doppler and code phase
Step 3: Tracking     — PLL/FLL/DLL, one step at a time; check lock
Step 4: Bit sync     — GPS/NavIC only
Step 5: Frame sync and navigation decode
Step 6: Pseudorange and position
```

Stop at the stage the user asked for. Acquisition-only or tracking-only tasks
end at Step 2 or Step 3.

### Step 0: Establish the input and the goal

Find out, from the prompt or by asking:

1. **Where the signal comes from**: a capture file (format, sample rate, complex
   baseband or real IF, IF value), a workspace variable, or nothing yet. Loaders
   for `.bb`, interleaved I/Q and MAT-files and the step-slicing pattern are in
   `references/input-capture.md`. Read it when the user has a capture or needs a
   test signal.
2. **The signal type**: GPS L1 C/A, Galileo E1B, NavIC L5/S, NavIC L1-SPS or
   QZSS L1C/A or L1C/B for the full chain. GPS decode and position, NavIC L1
   and QZSS need R2026b or later (`gnssFrameSynchronizer`), and NavIC L1 also a
   support file (Gotcha 14). The built-in acquirer and
   tracker also handle GPS L1CD, GPS L5I/L5Q and QZSS C/A at signal level.
3. **The goal**: acquire, track, decode or position. Check the capture length
   against the stage:

   | Goal | GPS L1 C/A | Galileo E1B | NavIC L5/S | NavIC L1 | QZSS L1C/A, L1C/B |
   |------|-----------|-------------|------------|----------|-------------------|
   | Acquire (strong signal) | 1 or 2 ms | 8 ms (two 4 ms steps) | 1 or 2 ms | 20 ms (two 10 ms codes) | 1 ms |
   | Track and check lock | ≥ 0.5 s | ≥ 0.5 s | ≥ 0.5 s | ≥ 0.5 s | ≥ 0.5 s |
   | Decode full ephemeris | ~50 s | ~35 s | ~60 s | ~18 s (one frame) | ≥ 48.5 s |
   | Position fix | ~50 s | ~35 s | ~60 s | ~18 s (one frame) | ≥ 55 s (6 s subframe gate) |

   The Acquire row is for strong signals. Real front-end captures usually need
   ~10 ms of noncoherent integration (Step 2), so do not tell the user 1 ms is enough.

4. **No signal yet**: for acquire and track, synthesize one with the pattern in
   `references/input-capture.md`. For decode or position the signal needs real
   encoded ephemeris and consistent timing. Generate it with
   `matlab-generate-gnss-waveform`, or reproduce the shipping example, which
   generates its own signal.

#### STOP: state the plan before running code

State as plain text, not only in code comments: the signal type, sample rate,
IF, the capture duration and the duration the goal needs, the stages you will
run, the PRN search range, and the toolboxes needed (Navigation Toolbox for
position). For NavIC L1, also state that it needs the L1 support file
(Gotcha 14). If the capture is too short for the goal, say which stage it will
reach. Offer the example's bundled `.mat` fallback only when reproducing that
example (Gotcha 9). In interactive use, wait for confirmation. In
non-interactive or eval runs, print the summary and continue.

### Step 1: Choose the receiver objects

| Signal | Acquire | Track | PRN range | Step | Reference |
|--------|---------|-------|-----------|------|-----------|
| GPS L1 C/A, position | `gnssSignalAcquirer` | `HelperGPSCACodeCarrierTracker` | 1–32 | 1 ms | `references/gps-receiver.md` |
| GPS L1 C/A, signal level | `gnssSignalAcquirer` | `gnssSignalTracker` | 1–32 | 1 ms | `references/receiver-common.md` |
| Galileo E1B | `HelperGNSSSignalAcquirer` | `HelperGNSSSignalTracker` | 1–50 | 4 ms | `references/galileo-receiver.md` |
| NavIC L5 / S | `gnssSignalAcquirer` | `gnssSignalTracker` | 1–14 | 1 ms | `references/navic-receiver.md` |
| NavIC L1-SPS (R2026b+) | `HelperGNSSSignalAcquirer` (`"NavIC L1P"`) | `HelperGNSSSignalTracker`, pilot `"NavIC L1P"` + data `"NavIC L1D"` | 1–14 | 10 ms | `references/navic-l1-receiver.md` |
| QZSS L1C/A, L1C/B (R2026b+) | `HelperGNSSSignalAcquirer` (`"QZSS C/A"`, `"QZSS C/B"`) | `HelperGNSSSignalTracker` | 193–202 | 1 ms | `references/qzss-receiver.md` |

Read `references/receiver-common.md` first for any task past acquisition. It
holds the handoff contract, tracker outputs, lock check, positioning math and
data-duration rules. Then read the constellation file. Copy the example helpers
listed in `references/helper-files.md` into the project folder before using
them. Helpers with the same name differ between examples, so keep one chain's
helpers per folder (Gotcha 15).

### Step 2: Acquisition

```matlab
acq = gnssSignalAcquirer(SampleRate=sampleRate, GNSSSignalType="GPS C/A", ...
    IntermediateFrequency=0);                               % 0 for complex baseband
acqTable = acq(rxWaveform(1:round(sampleRate*1e-3)), 1:32);  % exactly 1 ms (or 2 ms)
detectedSatTable = sortrows(acqTable(acqTable.IsDetected == 1,:));
```

- The input must be exactly one acquisition block (Gotcha 2).
- Rows come back strongest first, not in PRN order. Sort before seeding.
- `FrequencyOffset` is quantized to `FrequencyResolution` (500 Hz by default).
- Detection is relative (`DetectionThresholdFactor`, default 1.9). Report the
  rejected PRNs, not only the detected ones.
- For a position fix, require **≥ 4 detected** satellites before going on.
- **No or few detections on a real capture usually means a weak signal, not an
  empty sky.** One 1 ms block misses satellites below ~44–46 dB-Hz. Integrate
  noncoherently over ~10 ms, one PRN per call (Gotcha 13,
  `references/receiver-common.md` § Weak-signal acquisition).

**Verify:** the detected set is plausible (typically 6–12 GPS satellites from an
open-sky capture); absent PRNs are rejected; Doppler is within ±10 kHz.

### Step 3: Tracking

Seed the tracker from `detectedSatTable` (`PRNID`, `InitialFrequencyOffset`,
`InitialCodePhaseOffset`) and call it once per step in a loop. The code is in
`references/receiver-common.md` § Tracking outputs.

- The Doppler is `InitialFrequencyOffset - FrequencyEstimate` (Gotcha 4).
- Judge lock per PRN after ~200 ms of pull-in, against an absent PRN tracked the
  same way: locked PRNs show an imaginary-to-real power ratio above 1 (6–15 at
  50 dB-Hz, only 1.6–3.5 at 42 dB-Hz) and lower `rms(PhaseError)` than the
  absent PRN's ≈ 0.9 rad (`references/receiver-common.md` § Lock assessment).
- Plot per-PRN loop errors with `tiledlayout`/`nexttile`.

**Verify:** every PRN you report as locked shows the lock signature, and its
tracked Doppler is within the 1 ms main lobe (±1 kHz) of the acquisition estimate.

### Step 4: Bit synchronization (GPS C/A, NavIC L5/S, QZSS)

```matlab
bitStart = gnssBitSynchronize(imag(trackedWave(1:2000,isat)), 20);  % 20 code blocks per bit
```

Average the 20 blocks of each bit from `bitStart` on, then take
`imag(sym) < 0` as the bit. Galileo E1B and NavIC L1 have no bit-sync stage
(NavIC L1 has one 10 ms code per symbol).

### Step 5: Frame sync and navigation decode

Use the built-in `gnssFrameSynchronizer(SignalType="GPS-LNAV")` with
`HelperGPSLNAVDataDecode` (GPS, and QZSS, which carries an LNAV-format message;
the synchronizer returns the previous subframe, so use `HOWTOW*6 + 6` for
satellite positions), `HelperGalileoINAVFrameSynchronize` and
`bits2navdata` on `HelperGalileoNavigationData` (Galileo),
`HelperGNSSFrameSynchronize` and `HelperNavICDataDecode` (NavIC L5/S), and the
built-in `gnssFrameSynchronizer(SignalType="NavIC-L1")` fed data and pilot
symbols, then `HelperNavICDataDecode(frame,cfg,"NavIC L1-SPS")` (NavIC L1). Where
an example's own frame-sync helper and `gnssFrameSynchronizer` both cover a
signal, use the built-in.
Frame sync also detects polarity inversion. Apply it before decoding. Full patterns are in the
constellation reference.

**Verify:** decoded ephemeris fields are populated for each satellite. When the
signal was simulated, compare a few fields (week number, `Eccentricity`,
`SemiMajorAxisLength`) with the encoded values.

### Step 6: Pseudorange and position

Assemble the transmission delay from the stage observables and convert it to
pseudorange, then solve:

```matlab
[rxposest,~,hdop,vdop] = receiverposition(rho, satpos);   % [lat lon alt]
```

- GPS, QZSS and NavIC L5/S delay = code phase − tracking delay + bit-sync time +
  frame-sync time. **Galileo and NavIC L1 omit the bit-sync term** (Gotcha 7).
- Satellite positions come from the **decoded** ephemeris at transmission time:
  `HelperGNSSSatelliteStates` (GPS, QZSS), `gnssconstellation` on a RINEX-style
  timetable (Galileo, NavIC L5/S), or `HelperNavICSatelliteStates` (NavIC L1).
- Use only satellites still locked at the fix epoch: a satellite that lost lock
  keeps its decoded ephemeris, but its tracking delay is garbage (Gotcha 19).
- Add the decoded satellite clock and group-delay correction only if the signal
  contains that clock offset. If you cannot tell, solve both ways and keep the
  one with small post-fit residuals (Gotcha 20).
- `gnssconstellation` and `receiverposition` need Navigation Toolbox.

**Verify:** a plausible `[lat lon alt]`, `hdop` below ~20, post-fit residuals
of tens of meters (`references/receiver-common.md` § Check the post-fit
residuals), and, when the true
location is known, an error of meters to tens of meters. Check which path produced
the fix. The shipping GPS example's default 3 s run prints
`[39.0210 -76.8271 21.4613]` (8.50 m), but those numbers come from the bundled
`.mat`, not from the samples (Gotcha 9). A fix computed from the samples needs a
run of ≥ 50 s, about 30 minutes of wall clock for the GPS example.

## Key Functions

| Function | Purpose | Toolbox |
|----------|---------|---------|
| `gnssSignalAcquirer` | Acquire GPS C/A, L1CD, L5I/Q, NavIC L5/S, QZSS C/A | Satellite Communications |
| `gnssSignalTracker` | PLL/FLL/DLL tracking for the same signal types | Satellite Communications |
| `gnssBitSynchronize` | Bit-boundary search (GPS C/A, NavIC L5/S, QZSS) | Satellite Communications |
| `gnssFrameSynchronizer` | Frame alignment: GPS and QZSS (`"GPS-LNAV"` bits), NavIC L1 (data and pilot symbols); R2026b+ | Satellite Communications |
| `HelperGNSSSignalAcquirer`, `HelperGNSSSignalTracker` | Galileo E1B, NavIC L1 and QZSS acquire and track (example helpers) | Satellite Communications example |
| `HelperGPSCACodeCarrierTracker` | GPS C/A tracker exposing the NCO observables | Satellite Communications example |
| `comm.BasebandFileReader` | Read `.bb` captures one step at a time | Communications (installed with Satellite Communications) |
| `gnssconstellation` | Satellite ECEF position from ephemeris | Navigation |
| `receiverposition` | Least-squares position from pseudoranges | Navigation |

## Gotchas

1. **Galileo has no built-in acquirer or tracker.** `gnssSignalAcquirer` and
   `gnssSignalTracker` reject `"Galileo E1B"`. Use `HelperGNSSSignalAcquirer` and
   `HelperGNSSSignalTracker` from `GalileoGNSSReceiverPositioningExample`, with
   `GNSSSignalType = "Galileo E1B"` (with the space). Do not invent an option on
   the built-ins and do not hand-roll correlation.

2. **`gnssSignalAcquirer` takes an exact input length.** C/A codes (GPS, NavIC,
   QZSS) take `SampleRate*1e-3` or `SampleRate*2e-3` samples, L5I/L5Q 2 ms and
   L1CD 20 ms. A longer buffer errors. Pass one step, not the capture.

3. **The acquisition table is sorted by correlation strength, not PRN.** `sortrows`
   before seeding the tracker so channel order is predictable.

4. **`FrequencyEstimate` has the opposite sign to the residual Doppler.** Tracked
   Doppler = `InitialFrequencyOffset - FrequencyEstimate`. Adding them doubles the
   error. `trackInfo` fields are one row per call; stack them with `vertcat`.

5. **Two tracker output contracts.** `HelperGPSCACodeCarrierTracker` returns seven
   outputs, with the code NCO as the tracking observable. `gnssSignalTracker`
   and the Galileo helper return `[trackedWave, trackInfo]`, and the observable
   is `trackInfo.DelayEstimate`. Do not mix them.

6. **Acquire once, then hold.** Re-running acquisition every step is wrong and
   slow. Tracking carries the estimates forward.

7. **Pseudorange terms differ by constellation.** GPS, QZSS and NavIC L5/S use four
   terms (acquisition, tracking, bit sync, frame sync). Galileo and NavIC L1 use
   three (no bit sync). Adding a GPS-style bit-sync term to Galileo shifts every range.

8. **Decode and position need long captures.** GPS ~50 s (subframes 2 and 3),
   Galileo ~35 s, NavIC ~60 s. A 3 s capture can acquire and track but cannot
   decode full ephemeris. Say this before running, not after it fails.

9. **The examples' bundled `.mat` fallback is for their default scenario only.**
   `receiverPositionProperties.mat`, `GalileoRxPosProperties.mat`,
   `NavICreceiverPositionProperties.mat`,
   `NavICL1ReceiverPositionProperties.mat` and
   `QZSSReceiverPositionProperties.mat` hold observables from the example's own
   full-length run. Even in the example, the short run's fix comes from the file,
   not from the samples. Loaded with any other capture, they return the example's
   position, not the user's. Use them only to reproduce the example, and say the
   fix is stored, not estimated. The examples also decide when to use the file,
   and when to fix, in different ways: Galileo falls back only when fewer than
   four satellites decoded, but NavIC L5/S loads the file for any run under
   60 s, over a fix it computed from the samples, and its fix from the samples
   is wrong in R2026b (decoded TOWC and WN are 0; `references/navic-receiver.md`). QZSS fixes only at 6 s
   subframe boundaries, and NavIC L1 every 18 s. Each constellation reference
   has a "When the example computes a fix" section; read it before choosing a
   run length.

10. **Satellite positions must come from the decoded ephemeris.** Feeding the
    ephemeris that generated a simulated signal into `gnssconstellation` or
    `HelperGNSSSatelliteStates` skips the decode and hides decode errors.

11. **Position needs ≥ 4 satellites and Navigation Toolbox.** Fewer than four
    detected or decoded satellites give no 3-D fix. Acquire, track and decode work
    with Satellite Communications Toolbox alone.

12. **Baseband means IF = 0.** Set `IntermediateFrequency = 0` on the built-ins
    (and `CenterFrequency = 0` on `HelperGPSCACodeCarrierTracker`) for complex
    baseband. Set the real IF only for a real IF capture.

13. **Weak captures need noncoherent acquisition, and `corrmat` layers are not in
    PRN order.** At 42 dB-Hz one 1 or 2 ms block detects nothing. Sum
    `abs(corrmat).^2` over ~10 blocks. The layers of `corrmat` (like the table rows)
    are ordered by correlation strength, so summing layer `k` across calls mixes
    satellites. Acquire one PRN per call. `NumNonCoherentBlocks` is not a settable
    property in the shipped object.

14. **NavIC L1 needs a support file whose download requires accepting Terms of
    Use.** Without `L1Dataset.zip` unzipped in `prefdir`, the first call that
    needs the codes errors: `navicL1Codes`, the first call (not the
    construction) of the Helper acquirer or tracker, and
    `setup(navicWaveformGenerator)`. Do not write your own check or error
    message. Let MATLAB raise its own error
    (`satcom:navicL1Codes:InitialConditionsNotFound`), which shows the Terms of
    Use and the download link. Relay it to the user and stop there. Never
    accept the terms or download the file on the user's behalf
    (`references/navic-l1-receiver.md` § Prerequisites).

15. **Same-named example helpers differ between examples.** The NavIC L1 and
    QZSS examples share one version of `HelperGNSSSignalAcquirer`/
    `HelperGNSSSignalTracker` that accepts `"NavIC L1P"`/`"NavIC L1D"` and
    `"QZSS C/B"`; the Galileo example's copies reject them, and
    `HelperNavICDataDecode` differs between the L1 and L5/S examples. Copying two
    examples into one folder overwrites one set. Keep one chain per folder.
    NavIC L1 also needs `HelperNavICDataDecode(..., "NavIC L1-SPS")`: without
    it the helper decodes as L5.

16. **QZSS PRNs are 193–202,** the RINEX satellite number + 192. Searching 1–32
    finds nothing. `"QZSS C/B"` exists only on the example helpers; the built-ins
    take `"QZSS C/A"`.

17. **Never seed a tracker channel with code phase exactly 0.** In R2026b one
    channel with `InitialCodePhaseOffset = 0` breaks lock on all channels of
    `gnssSignalTracker` and `HelperGNSSSignalTracker`, with no warning. This bites
    when adding an absent PRN as a lock reference: seed it away from zero (for
    example 1000 Hz, 500 chips).

18. **`comm.BasebandFileReader` has no `NumSamplesInData` or `DataType`
    property.** They are fields of `info(reader)`, with `NumSamplesRead`. The
    properties are `Filename`, `SampleRate`, `CenterFrequency`, `NumChannels`,
    `Metadata`, `SamplesPerFrame` and `CyclicRepetition`.

19. **A satellite that lost lock still has decoded ephemeris.** Its tracking
    delay at the fix epoch is meaningless, and one such satellite moves the fix
    by kilometers. Keep only satellites that decoded at the latest subframe
    boundary and still show the lock signature
    (`references/receiver-common.md` § Use only satellites that are still
    locked at the fix).

20. **Apply the satellite clock correction only if the signal contains the
    clock offset.** A real-sky signal does. A simulated one does only if its
    channel delayed each satellite by its clock offset too. When you cannot
    tell, solve with and without it: the wrong choice leaves post-fit residuals
    of kilometers or more. Report the choice and the residuals
    (`references/receiver-common.md` § Satellite clock and group-delay
    correction).

21. **If a loop does not lock, tune its noise bandwidths** (`PLLNoiseBandwidth`,
    `FLLNoiseBandwidth`, `DLLNoiseBandwidth`) after checking the acquisition
    Doppler, IF and sample rate: narrower for weak signals, wider for high dynamics.

## Conventions

- Name=Value syntax for object construction; set nontunable seeding properties
  before the first call
- One processing step per call: 1 ms (GPS, NavIC L5/S), 4 ms (Galileo) or
  10 ms (NavIC L1); 1 ms for QZSS
- Report detected and rejected PRNs, per-PRN Doppler and lock status, and the
  stage the capture length allowed
- `tiledlayout`/`nexttile` for per-PRN plots
- For a receiver that runs from samples past tracking, structure the loop the
  way the examples do: one processing step per iteration and a state machine
  (`switch nxtState` with states such as `"acquisition"`, `"tracking"`,
  `"bit-synchronization"`, `"frame-sync"`, `"data-decode"`, `"pos-estimate"`).
  It is easier to read, and to compare with the example, than sequential
  sections.
- Copy example helpers into the project folder; do not depend on `openExample`
  staying on the path

----

Copyright 2026 The MathWorks, Inc.

----

# GNSS Receiver Chain: Shared Stages, Observables, and Positioning

## Receiver stages (all constellations)

```
baseband capture → acquisition → tracking → bit sync → frame sync
                 → nav decode  → pseudorange assembly → satellite positions
                 → receiverposition (least squares) → lat/lon/alt + error
```

- **Acquisition**: 2-D correlation over code phase × Doppler. Detects visible
  satellites and returns the coarse Doppler and code-phase offset for each PRN.
- **Tracking**: closed-loop PLL (phase), FLL (frequency) and DLL (code delay).
  Refines the coarse estimates and produces one integrated sample per code block.
- **Bit sync** (`gnssBitSynchronize`): finds the bit-transition boundary among
  the code blocks per bit (20 for GPS C/A and NavIC L5/S). Galileo E1B has no
  separate bit-sync stage.
- **Frame sync**: matches the preamble or sync word to find the subframe
  (GPS/NavIC) or page (Galileo) start, and detects bit inversion.
- **Nav decode**: extracts ephemeris and clock corrections from the symbols.
- **Positioning**: assembles pseudoranges from the timing observables, computes
  satellite positions at transmission time, and solves for the receiver position.

## Two acquisition/tracking styles

| Style | Objects | Constellations |
|-------|---------|----------------|
| **Built-in System objects** | `gnssSignalAcquirer`, `gnssSignalTracker` | GPS C/A, GPS L1CD, GPS L5I/L5Q, NavIC L5/S, QZSS C/A |
| **Example helper objects** | `HelperGNSSSignalAcquirer`, `HelperGNSSSignalTracker` | Galileo E1B |

The built-in `GNSSSignalType` set is `"GPS C/A"`, `"GPS L1CD"`, `"GPS L5I"`,
`"GPS L5Q"`, `"NavIC L5 C/A"`, `"NavIC S C/A"` and `"QZSS C/A"`. **Galileo is not
in this set.** Galileo uses the example helper objects with
`GNSSSignalType = "Galileo E1B"`. These have the same interface but wrap
Galileo-specific correlation.

The GPS end-to-end chain tracks with a third object,
`HelperGPSCACodeCarrierTracker`. It exposes the per-loop NCO outputs used for the
position observables. For signal-level GPS work (acquire and track, no position),
the built-in `gnssSignalTracker` is enough.

## Acquisition input length

`gnssSignalAcquirer` validates the input length exactly:

| `GNSSSignalType` | Input length (samples) |
|------------------|------------------------|
| `"GPS C/A"`, `"NavIC L5 C/A"`, `"NavIC S C/A"`, `"QZSS C/A"` | `SampleRate*1e-3` or `SampleRate*2e-3` |
| `"GPS L5I"`, `"GPS L5Q"` | `SampleRate*2e-3` |
| `"GPS L1CD"` | `SampleRate*20e-3` (set `FrequencyResolution = 50`) |

Pass one processing step of the capture, not the whole buffer. Choose
`SampleRate` so that `SampleRate*1e-3` is an integer.

## Acquisition → tracking handoff (shared contract)

The acquirer returns a table with one row per searched PRN, **ordered by
decreasing correlation peak, not by PRN**:

| Column | Meaning |
|--------|---------|
| `PRNID` | Satellite PRN/SVID |
| `FrequencyOffset` | Coarse Doppler (Hz), quantized to `FrequencyResolution` (default 500 Hz) |
| `CodePhaseOffset` | Coarse code phase (chips) |
| `IsDetected` | Detection flag (peak ratio above `DetectionThresholdFactor`, default 1.9) |

Seed the tracker from the detected rows:

```matlab
detectedSatTable = sortrows(acqTable(acqTable.IsDetected == 1,:));
sigTracker.PRNID                  = detectedSatTable.PRNID;
sigTracker.InitialFrequencyOffset = detectedSatTable.FrequencyOffset;
sigTracker.InitialCodePhaseOffset = detectedSatTable.CodePhaseOffset;
```

Set the seeding properties before the first call. They are nontunable.

## Weak-signal acquisition (noncoherent integration)

One 1 or 2 ms block with the default `DetectionThresholdFactor` misses satellites
at ordinary open-sky levels. Measured on synthetic GPS C/A (real 8-bit IF,
16.368 MHz): **no detections at 42 dB-Hz, and only some PRNs at 44–46 dB-Hz.** When
a real capture gives no or few detections, integrate noncoherently: sum
`abs(corrmat).^2` over several consecutive 1 ms blocks and detect on the summed
surface.

**`corrmat` layers are ordered by correlation strength, not by `prnid`** (same as the
table rows). Summing layer `k` across calls therefore mixes satellites. Acquire one
PRN per call so each sum stays with its PRN:

```matlab
acq = gnssSignalAcquirer(SampleRate=fs, IntermediateFrequency=intermediateFreq);
freqBins = acq.FrequencyRange(1):acq.FrequencyResolution:acq.FrequencyRange(2);
samplesPerMs = round(fs*1e-3);
numBlocks = 10;                                   % 10 ms noncoherent
prnList = 1:32;
peakRatio = zeros(numel(prnList),1); dopplerHz = peakRatio; codePhase = peakRatio;
for ip = 1:numel(prnList)
    S = 0;
    for k = 1:numBlocks
        [~, cm] = acq(rxWaveform((k-1)*samplesPerMs + (1:samplesPerMs)), prnList(ip));
        S = S + abs(cm).^2;                       % code phase x Doppler
    end
    [peak, idx] = max(S, [], "all");
    peakRatio(ip) = peak/median(S, "all");
    [row, col] = ind2sub(size(S), idx);
    dopplerHz(ip) = freqBins(col);
    codePhase(ip) = (row-1)*1023/samplesPerMs;     % chips
end
release(acq)
isDetected = peakRatio > 2*median(peakRatio);     % present PRNs stand far above the rest
```

Measured with 10 blocks: present PRNs gave `peakRatio` 12–16 at 42 dB-Hz (7–8 at
38 dB-Hz), absent PRNs at most 3.9. Code phase came out exact and Doppler within one
500 Hz bin. Seed the tracker from these values as from the table. Bit transitions
inside the window cost little, because the sum is noncoherent.

## Tracking outputs

`[trackedWave, trackInfo] = sigTracker(chunk)` returns one row per
`IntegrationTime` (1 ms for C/A codes) and one column per PRN. Each field of
`trackInfo` (`PhaseError`, `PhaseEstimate`, `FrequencyError`,
`FrequencyEstimate`, `DelayError`, `DelayEstimate`) is the same size as
`trackedWave`. Stack steps with `vertcat`:

```matlab
for istep = 1:numSteps
    idx = (istep-1)*samplesPerStep + (1:samplesPerStep);
    [trackedWave(istep,:), trackInfo(istep)] = sigTracker(rxWaveform(idx));
end
phaseErr  = vertcat(trackInfo.PhaseError);          % numSteps-by-numSat
freqEst   = vertcat(trackInfo.FrequencyEstimate);
dopplerHz = detectedSatTable.FrequencyOffset.' - freqEst(end,:);   % note the minus sign
```

**`FrequencyEstimate` is the NCO correction, the negative of the residual
Doppler.** The tracked Doppler is `InitialFrequencyOffset - FrequencyEstimate`.
Verified on a synthetic GPS C/A signal: true Doppler 800 Hz, acquired 1000 Hz,
`FrequencyEstimate` converged to +196 Hz, so 1000 − 196 = 804 Hz.

## Lock assessment

After the PLL locks, the data bits sit on the imaginary part of `trackedWave`.
Judge lock per PRN over the settled portion (skip the first ~200 ms of pull-in):

| Indicator | Locked | Not locked |
|-----------|--------|------------|
| `mean(imag(w).^2) / mean(real(w).^2)` | ≫ 1 (6–15 measured) | ≈ 1 |
| `rms(PhaseError)` (rad) | 0.25–0.4 measured | ≈ 0.9 (uniform phase) |
| `InitialFrequencyOffset - FrequencyEstimate` | settles within a few Hz of the true Doppler | drifts |

Measured on synthetic GPS C/A at −20 dB SNR (C/N0 ≈ 50 dB-Hz), 10.23 MHz, 1 s,
default loop bandwidths: four present PRNs versus one absent PRN.

**Seed the absent reference PRN with a nonzero code phase.** In R2026b, an
`InitialCodePhaseOffset` of exactly 0 on any one channel breaks lock on every
channel of `gnssSignalTracker` and of `HelperGNSSSignalTracker` (all channels
drop to imag/real ≈ 1). A Doppler seed of 0 affects only its own channel.
Measured 2026-11-16: five locked QZSS C/B channels (imag/real 37–96) all
read ≈ 1 once an absent PRN seeded at code phase 0 was added; seeded at 500
chips, they stayed locked. Seed a reference channel at, for example, 1000 Hz
and 500 chips, or track it in its own tracker object.

At **42 dB-Hz** (real 8-bit IF, 16.368 MHz, 0.5 s) the same loops stayed locked,
with tracked Doppler within 13 Hz of truth, but the signature is much weaker:
imaginary/real power ratio **1.6–3.5** and `rms(PhaseError)` **0.55–0.75 rad**.
Do not apply the 50 dB-Hz numbers as fixed thresholds. Compare each PRN with an
absent PRN tracked the same way (ratio ≈ 1, phase error ≈ 0.9 rad). Also check that
the tracked Doppler settles rather than drifts.

## Positioning math (all constellations)

The receiver never measures true range. It reconstructs the signal
**transmission delay** by summing the timing offset that each stage recovers:

```
transmission delay = codePhaseOffset/chipRate          (acquisition)
                   - trackingDelayEstimate/chipRate     (tracking DLL)
                   + bitSyncTime                        (GPS / NavIC only)
                   + frameSyncTime                      (subframe/page start)
pseudorange rho = delay * c
```

Then, with the ephemeris decoded, compute each satellite's ECEF position at its
transmission time and solve by least squares:

```matlab
c = physconst("LightSpeed");
% ... assemble rho (N-by-1) per the constellation reference ...
satpos = zeros(numSat,3);
for isat = 1:numSat
    satpos(isat,:) = gnssconstellation(transmissionTime(isat), rxtimetable(isat,:));
end
[rxposest,~,hdop,vdop,info] = receiverposition(rho, satpos);   % [lat lon alt]
estRxPosNED   = lla2ned(rxposest,[rxlat rxlon rxalt],"ellipsoid");
distanceError = vecnorm(estRxPosNED);                          % meters
```

- `gnssconstellation` and `receiverposition` are **Navigation Toolbox**. There is
  no Satellite Communications Toolbox equivalent.
- GPS uses `HelperGNSSSatelliteStates` to get ECEF positions from the decoded
  configuration directly. Galileo and NavIC build a RINEX-style `timetable` from
  the decoded ephemeris and call `gnssconstellation` for each satellite.
- `hdop > 20` means poor geometry; expect a large error.
- Satellite positions must come from the **decoded** ephemeris. Using the
  ephemeris that generated a simulated signal skips nav decode and hides decode
  errors.

### Use only satellites that are still locked at the fix

The tracking observable is read at one step (the fix epoch) for every
satellite. A satellite that lost lock before that step still has decoded
ephemeris from earlier subframes, but its delay estimate (or code NCO) at the
fix epoch is meaningless, and one such satellite pulls the whole fix off by
kilometers. Before solving, keep only the satellites that:

- produced a frame-synchronizer output at the latest subframe boundary, not
  only at earlier ones, and
- still show the lock signature (imag/real power ratio well above 1) over the
  last subframe (§ Lock assessment).

Measured on a recorded 52 s GPS L1 C/A run (R2026b, 2026-11-17): PRN 29 had
decoded full ephemeris but lost lock in its last 6 s (imag/real ratio fell from
44–73 to 1.0). With it the fix was 2.9 km off and the rms post-fit residual
1.06 km; without it, 14.1 m and 17.6 m.

### Check the post-fit residuals

After `receiverposition`, compute the residuals at the solution, with the
common receiver clock term removed:

```matlab
rxECEF = lla2ecef(rxposest);
res = rho - vecnorm(satpos - rxECEF, 2, 2);
res = res - mean(res);                     % remove the receiver clock bias
fprintf("rms post-fit residual %.1f m, worst %.1f m\n", rms(res), max(abs(res)));
```

Expect tens of meters for a correctly decoded simulated signal. Hundreds of
meters or more means one input is inconsistent: a satellite that lost lock, a
wrong transmission time, or a clock correction that does not match the signal
(next section). With five or more satellites, drop the satellite with the worst
residual, solve again, and report what you dropped and why.

### Satellite clock and group-delay correction: decide from the signal

The decoded message carries the satellite clock terms (`af0 af1 af2` or
`SVClockBias`, `SVClockDrift`, `SVClockDriftRate`, and a group delay). Add
`dt = af0 + af1*(t - toc) + af2*(t - toc)^2` (plus the group delay) as
`rho + dt*c` **only when the signal's transmit timing contains that clock
offset.** A real-sky signal always does. A simulated signal does only if its
generator or channel delayed each satellite by its clock offset as well as its
geometric delay. When you can see how the signal was made, check that delay
model.

When you cannot tell, decide from the data: solve with and without the
correction and compare the post-fit residuals. Decoded clock offsets differ
between satellites by up to milliseconds (hundreds of kilometers of range), so
the wrong choice cannot fit. Measured on a simulated Galileo E1B signal with
decoded clock offsets up to 1.6 ms (R2026b, 2026-11-17): without the
correction, 22 m rms residual and 35.7 m error; with it, 108 km and 374 km.
State which choice you made and the residuals that support it. When all
decoded clock terms are zero, the choice makes no difference.

## Data duration and the `.mat` fallback

Positioning needs a long capture, because the receiver must decode ephemeris
subframes or pages that repeat only every several seconds:

| Constellation | Minimum data to first fix | Step time |
|---------------|---------------------------|-----------|
| GPS L1 C/A | ~50 s (subframes 2 and 3 need 48.5 s) | 1 ms |
| Galileo E1B | ~35 s (one I/NAV subframe = 30 s) | 4 ms |
| NavIC L5/S | ~60 s (subframe = 12 s) | 1 ms |

The shipping examples default to a short run (1–3 s) and load bundled `.mat` files
(`receiverPositionProperties.mat`, `GalileoRxPosProperties.mat`,
`NavICreceiverPositionProperties.mat`). These hold the pseudoranges and satellite
positions from an earlier full-length run. The short run's own samples are used
only for acquisition and tracking, and its printed fix is the stored one. It
does not show that the receiver positioned from the samples. **The fallback is
valid only for the example's default RINEX file and receiver location.** For any
other capture it returns the example's position, not the user's. Use it only when
reproducing the example, and say so in the output.

GPS example, R2026b: the default 3 s run takes about 110 s and prints the stored
fix `[39.0210 -76.8271 21.4613]` (8.50 m). A run that estimates the position
from the samples (≥ 50 s of signal) takes about 30 minutes.

## Processing loop model

Process the capture one step at a time at a fixed `stepTime` (GPS/NavIC 1 ms,
Galileo 4 ms): slice `samplesPerStep = SampleRate*stepTime` samples, then feed the
receiver state machine (acquisition, tracking, frame sync, data decode,
position estimate). Acquire once on the first useful step, then hold. In the
shipping examples the generator runs in the same loop. They skip the first
`rxWaitTime`/`rxWaitSteps` because the modeled 60–120 ms propagation delay makes
the early samples pure noise. A recorded capture does not need that wait.

## Toolboxes

| Stage | Toolbox |
|-------|---------|
| Acquisition, tracking, bit sync, frame sync, decode | Satellite Communications |
| `gnssconstellation`, `receiverposition` | **Navigation (required for positioning)** |
| `rinexread` (Galileo and NavIC RINEX data in the examples) | Navigation |

Acquire, track and decode need Satellite Communications Toolbox only. A position
fix needs Navigation Toolbox as well.

----

Copyright 2026 The MathWorks, Inc.

----

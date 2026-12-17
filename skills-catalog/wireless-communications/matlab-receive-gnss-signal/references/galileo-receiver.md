# Galileo E1B Receiver Chain

Acquisition and tracking with the **example helper objects**
`HelperGNSSSignalAcquirer` and `HelperGNSSSignalTracker` (the built-in
`gnssSignalAcquirer`/`gnssSignalTracker` do not support Galileo), then frame sync,
I/NAV decode and position. Pattern from
`shared_nav_satcom/GalileoGNSSReceiverPositioningExample`.

## Helper and data files

From `shared_nav_satcom/GalileoGNSSReceiverPositioningExample`:
`HelperGNSSSignalAcquirer.m`, `HelperGNSSSignalTracker.m`,
`HelperGalileoINAVFrameSynchronize.m`, `HelperGalileoNavigationData.m`,
`HelperGNSSConvertTime.m` and `GalileoRxPosProperties.mat`. The
satellite-position timetable takes its variable names from the example's Galileo
RINEX table (`CUIB00BRA_R_20251762130_15M_01S_MN.rnx`, read with `rinexread`).

## Parameters (from the example)

```matlab
WaveformType = "E1B";
simulationDuration = 1;           % s (short run; use >=35 for a live fix)
minSimulationDuration = 35;       % I/NAV subframe = 30 s
sampleRate = 16e6;                % E1B BOC needs a high rate
stepTime = 4e-3;                  % 4 ms processing chunk (Galileo)
numSteps = floor(simulationDuration/stepTime);

rxWaitSteps = 25;                 % steps (one step = 4 ms)
maxNumTrackingChannels = 8;
PLLNoiseBW = 40; FLLNoiseBW = 4; DLLNoiseBW = 1.5;   % Hz
numSymPerPagePart = 250;          % I/NAV page part = 250 symbols
c = physconst("LightSpeed");
```

## Acquisition (Helper object — Galileo only)

`GNSSSignalType` is `"Galileo " + WaveformType` (e.g. `"Galileo E1B"`). The
example searches SVID 1–50 and passes the previous chunk plus the current one
(`[prevwave; irxwave]`) so the correlation window straddles the code boundary:

```matlab
sigAcquisition = HelperGNSSSignalAcquirer;
sigAcquisition.SampleRate = sampleRate;
sigAcquisition.GNSSSignalType = "Galileo " + WaveformType;
sigAcquisition.FrequencyResolution = 125;         % Hz

[acqd,corrval] = sigAcquisition([prevwave; irxwave],1:50);
acqIdx = acqd.IsDetected == 1;
numRxSat = min(maxNumTrackingChannels, nnz(acqIdx));
detectedSatTable = sortrows(acqd(1:numRxSat,:));  % rows come strongest-first, so 1:numRxSat are detected
svidToSearch = detectedSatTable.PRNID;
% position only: require sum(acqIdx) >= 4 to go on, else exit
```

## Tracking (Helper object)

```matlab
sigTracker = HelperGNSSSignalTracker( ...
    GNSSSignalType=sigAcquisition.GNSSSignalType, SampleRate=sampleRate, ...
    PLLNoiseBandwidth=PLLNoiseBW, FLLNoiseBandwidth=FLLNoiseBW, DLLNoiseBandwidth=DLLNoiseBW);
sigTracker.PRNID                 = svidToSearch;
sigTracker.InitialFrequencyOffset= detectedSatTable.FrequencyOffset;
sigTracker.InitialCodePhaseOffset= detectedSatTable.CodePhaseOffset;
codeOffsetTime = sigTracker.InitialCodePhaseOffset/chipRate;   % acquisition observable

% Per step (all channels at once):
[trackedWave(rxistep,:),trackInfo(rxistep)] = sigTracker(irxwave);
```

`trackInfo(rxistep)` has fields `PhaseError/Estimate`, `FrequencyError/Estimate`,
`DelayError/DelayEstimate`. `DelayEstimate` is the tracking observable.

## Frame sync + I/NAV decode

Galileo has **no separate bit-sync stage** — the page-part structure is handled
in frame sync. Symbols are `imag(rxSamples) < 0`:

```matlab
% Frame sync per satellite (needs >=3 page parts accumulated)
irxsyms = imag(rxSamples{isat}.') < 0;
[SFstartIdx,irxsyms,isInverted] = HelperGalileoINAVFrameSynchronize(irxsyms);
framesyncTime = satSFstartIdx*stepTime;               % frame-sync observable

% Data decode per 500-symbol page (even+odd):
irxsyms = imag(rxSamples{isat}(startIdx:endIdx).') < 0;
towBitIdx(isat) = bits2navdata(rxDataObj, xor(invertedBitsSatIdx(isat),irxsyms), svidToSearch(isat));
```

`rxDataObj` is a `HelperGalileoNavigationData(SignalType=WaveformType)` instance
that accumulates `Ephemeris` and `Clock` structs as pages decode.

## Pseudorange assembly and position

Galileo delay = acquisition + frame-sync − tracking (no bit-sync term):

```matlab
trackingOffsetTime = trackInfo(rxistep-1).DelayEstimate/chipRate;
delayEst = codeOffsetTime + framesyncTime - trackingOffsetTime';
rho = delayEst*c;
```

Satellite positions use a RINEX-style timetable + `gnssconstellation`:

```matlab
eph = rxDataObj.Ephemeris; clock = rxDataObj.Clock;
Time = HelperGNSSConvertTime(eph.WeekNumber, clock.Toc);
rxtimetable = timetable(Time, eph.SatelliteID, clock.SVClockBias, ..., galweek);
rxtimetable.Properties.VariableNames = [rinexdata.Galileo.Properties.VariableNames(1:21) {'GALWeek'}];
transmissionTime = HelperGNSSConvertTime(galweek,tow) + seconds((rxistep-1-refrxistep)*stepTime);

satpos = zeros(numRxSat,3);
for isat = 1:numRxSat
    satpos(isat,:) = gnssconstellation(transmissionTime(isat), rxtimetable(isat,:));
end
[rxposest,~,hdop,vdop,info] = receiverposition(rho, satpos);
distanceError = vecnorm(lla2ned(rxposest,[rxlat rxlon rxalt],"ellipsoid"));
```

## Short-run `.mat` fallback

```matlab
if length(rxDataObj.Ephemeris.SatelliteID) < 4
    load("GalileoRxPosProperties.mat")   % observables from a full >=35 s run
end
```

The fallback depends on what was decoded (fewer than four satellites), not on
the configured duration. Of the receiver examples, this is the right pattern.

## When the example computes a fix

From 35 s (`minSimulationDuration`) on, once per `posUpdatePeriod`
(`posUpdateFrequency = 1` Hz by default), from both the `tracking` and
`data-decode` states. After each fix it goes back to tracking, so a long run gives
a position track (`allrxposest`, `allposerrors`). The transmission time of each
fix is propagated from the decoded TOW:
`HelperGNSSConvertTime(galweek,tow) + seconds((rxistep - 1 - refrxistep)*stepTime)`.
This is the pattern to follow for continuous positioning.

- The trigger is `~mod(istep*stepTime, posUpdatePeriod)`, so the period must be
  a whole number of 4 ms steps. Checked in R2026b MATLAB: 1, 2, 5, 10 and 25 Hz
  fire every period, but 4 Hz (62.5 steps) fires only every 0.5 s, with no
  warning. A step-count test, `mod(istep, round(posUpdatePeriod/stepTime)) == 0`,
  says what it does.
- The pseudorange is `codeOffsetTime + framesyncTime - trackingOffsetTime`
  with no satellite clock or group-delay correction. Whether to add the decoded
  correction depends on the signal, not on the constellation: decide as in
  `references/receiver-common.md` § Satellite clock and group-delay correction,
  and check the post-fit residuals.
- The example's own duration guidance is inconsistent: a code comment says
  "greater than or equal to 32 seconds", while `minSimulationDuration = 35`.
  Use 35 s.

## Galileo receiver gotchas

1. **Built-in acquirer/tracker reject Galileo.** Must use
   `HelperGNSSSignalAcquirer`/`HelperGNSSSignalTracker`. `GNSSSignalType` string
   is `"Galileo E1B"` (with the space), not `"E1B"`.

2. **No bit-sync term in the pseudorange.** Galileo's delay is
   acquisition + frame-sync − tracking only. Adding a GPS-style bit-sync term is
   wrong.

3. **Acquisition straddles two chunks.** Pass `[prevwave; irxwave]`, not just the
   current chunk — the 4 ms E1B code needs the extra window for a clean peak.

4. **`FrequencyResolution = 125` Hz.** Coarser resolution misses E1B BOC peaks;
   the mesh Doppler axis is `-5e3:125:5e3`.

5. **Symbols per page part = 250; a full page = 500 (even + odd).** Decode in
   500-symbol chunks; the first page must be even (`checkFirstPageIsEven`).

----

Copyright 2026 The MathWorks, Inc.

----

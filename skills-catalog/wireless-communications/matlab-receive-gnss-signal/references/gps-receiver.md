# GPS L1 C/A Receiver Chain

Acquisition with the built-in `gnssSignalAcquirer`, tracking with the example
`HelperGPSCACodeCarrierTracker`, then bit sync with `gnssBitSynchronize`, frame
sync with the built-in `gnssFrameSynchronizer(SignalType="GPS-LNAV")`, LNAV decode
and position (R2026b or later for `gnssFrameSynchronizer`). Pattern from
`shared_nav_satcom/EndtoEndGPSLNAVReceiverExample`. Its
default 3 s run (about 110 s on R2026b) prints `[39.0210 -76.8271 21.4613]`,
8.50 m, from the bundled `.mat`, not from the samples. An estimate from the
samples needs `simulatedDataDuration >= 50` and takes about 30 minutes.

## Helper and data files

From `shared_nav_satcom/EndtoEndGPSLNAVReceiverExample`:
`HelperGPSCACodeCarrierTracker.m`, `HelperGPSLNAVDataDecode.m`, `HelperGPSLNAVWordDecode.m`,
`HelperGNSSSatelliteStates.m`, `HelperGPSConvertTime.m`,
`HelperGPSNavigationConfig.m` and `receiverPositionProperties.mat`.

## Parameters (from the verified example)

```matlab
simulatedDataDuration = 3;        % seconds (short run; use >=50 for a live fix)
samplingRate = 10.23e6;           % Hz
stepTime = 1e-3;                  % 1 ms processing chunk (fixed for GPS C/A)
numSteps = simulatedDataDuration/stepTime + 1;
numCACodeBlocksPerBit = 20;       % 50 bps data, 1 ms C/A block

rxWaitTime = 100;                 % ms — skip pure-noise leading samples
maxNumTrackingChannels = 8;
PLLNoiseBW = 90;  FLLNoiseBW = 4;  DLLNoiseBW = 3;   % Hz
numBitsForBitSync = 100;
numWaitingStepsForBitSync = numCACodeBlocksPerBit*numBitsForBitSync;

minTimeForPosEst = 48.5;          % need subframes 2 & 3
minStepsForPosEst = minTimeForPosEst/stepTime;
c = physconst("LightSpeed");
```

## Acquisition (built-in `gnssSignalAcquirer`)

Run once, on the first useful 1 ms step, over PRN 1–32. `waveform` is that one
step (`samplingRate*1e-3` samples); a longer buffer errors.

```matlab
initialsync = gnssSignalAcquirer;
initialsync.SampleRate = samplingRate;
initialsync.IntermediateFrequency = 0;         % baseband

[y,corrval] = initialsync(waveform,1:32);      % waveform: one 1 ms step
PRNIDsToSearch = y(y(:,4).IsDetected==1,1).PRNID.';
doppleroffsets = y(y(:,4).IsDetected==1,2).FrequencyOffset;
codephoffsets  = y(y(:,4).IsDetected==1,3).CodePhaseOffset;
numdetectsat = min(numel(PRNIDsToSearch), maxNumTrackingChannels);
```

`y` is the acquisition table (`PRNID`, `FrequencyOffset`, `CodePhaseOffset`,
`IsDetected`). `corrval` is the code-phase × Doppler correlation surface (mesh
it for a detection plot). Detected PRNs in the default example configuration:
`18 13 20 15 10 29 27 24 5 30 23`.

## Tracking (`HelperGPSCACodeCarrierTracker`, one per channel)

```matlab
for isat = 1:numdetectsat
    carrierCodeTrack{isat} = HelperGPSCACodeCarrierTracker;
    carrierCodeTrack{isat}.SampleRate            = samplingRate;
    carrierCodeTrack{isat}.CenterFrequency       = 0;
    carrierCodeTrack{isat}.PLLNoiseBandwidth     = PLLNoiseBW;
    carrierCodeTrack{isat}.FLLNoiseBandwidth     = FLLNoiseBW;
    carrierCodeTrack{isat}.DLLNoiseBandwidth     = DLLNoiseBW;
    carrierCodeTrack{isat}.PLLIntegrationTime    = 1;    % ms
    carrierCodeTrack{isat}.PRNID                 = PRNIDsToSearch(isat);
    carrierCodeTrack{isat}.InitialDopplerShift   = doppleroffsets(isat);
    carrierCodeTrack{isat}.InitialCodePhaseOffset= codephoffsets(isat);
    framesync{isat} = gnssFrameSynchronizer(SignalType="GPS-LNAV");
end
```

Per step, per satellite (7 outputs — this tracker exposes the NCO states):

```matlab
[integwave,fqyerr,fqyoffset,pherr,phoffset,derr,dnco] = carrierCodeTrack{isat}(waveform);
accuIntegWave(rxcntr,isat) = sum(integwave);
accuDelay(rxcntr,isat)     = dnco;      % code NCO — used for the tracking observable
```

## Bit sync, frame sync, LNAV decode

Once `numWaitingStepsForBitSync` steps are accumulated:

```matlab
% Bit synchronization (once per satellite)
maxTransitionLocation(isat) = gnssBitSynchronize( ...
    imag(accuIntegWave(1:numWaitingStepsForBitSync,isat)), numCACodeBlocksPerBit);

% Per subframe (6 s = 6000 steps): average 20 blocks/bit → symbols → bits
sym  = mean(reshape(samples, numCACodeBlocksPerBit, []));
bits = imag(sym) < 0;
rxsubframe = framesync{isat}(bits(:));         % 300-by-1, or empty until locked
if ~isempty(rxsubframe)
    s = info(framesync{isat});
    syncidx(isat) = s.SyncIndex;                 % subframe start, in bits (see below)
    lastDecodeStep(isat) = rxcntr;               % for the locked-at-fix check
    deccfg{isat}.PRNID = PRNIDsToSearch(isat);
    deccfg{isat} = HelperGPSLNAVDataDecode(rxsubframe, deccfg{isat});
end
```

Feed the synchronizer one subframe of hard bits (300 bits = 6 s) per call, as
above. What it returns and reports:

- `rxsubframe` is the **previous** complete subframe, so it lags the input by
  one subframe. The decoded `HOWTOW` therefore belongs to that earlier subframe:
  use `HOWTOW*6 + 6` as the time of week for satellite positions (as the QZSS
  example does). Measured on a 52 s recorded GPS run (R2026b, 2026-11-17):
  TOW + 6 s gave 14.1 m; TOW + 0 s was off by kilometers.
- `info(framesync{isat}).SyncIndex` is the bit position of the subframe
  boundary, counted from the first bit fed to the synchronizer, modulo the
  300-bit subframe (values 1–300). It does not change from call to call once
  locked. Any offset that is the same for all satellites (a whole number of
  subframes, or the choice of counting origin) goes into the receiver clock
  bias of the least-squares fix, so `SyncIndex` can be used as it is.
- `info(...).PolarityInverted` reports a 180° phase ambiguity. The output
  subframe decodes with `HelperGPSLNAVDataDecode` either way; checked on
  satellites with both polarities.

`deccfg{isat}` accumulates the decoded ephemeris (`WeekNumber`,
`ReferenceTimeOfEphemeris`, `SemiMajorAxisLength`, `MeanAnomaly`,
`Eccentricity`, … , `HOWTOW`).

## Pseudorange assembly and position

GPS reconstructs the transmission delay from all four stage observables:

```matlab
caChipRate = 1.023e6;
caCodeBlockDuration = 1e-3;
codeOffsetTime     = codephoffsets(1:numdetectsat)/caChipRate;            % acquisition
% keep satellites that decoded at the last subframe boundary (still locked)
use = syncidx(:) ~= 0 & lastDecodeStep(:) >= max(lastDecodeStep) - numCACodeBlocksPerBit;
fixStep = lastDecodeStep(find(use,1));     % the example's prev_cntr(1), from a locked satellite
trackingOffsetTime = accuDelay(fixStep,1:numdetectsat)/caChipRate;        % tracking
bitsyncTime   = (maxTransitionLocation(1:numdetectsat)-1)*caCodeBlockDuration;
framesyncTime = (double(syncidx(1:numdetectsat))-1)*numCACodeBlocksPerBit*caCodeBlockDuration;

delayEst  = codeOffsetTime(:) - trackingOffsetTime(:) + bitsyncTime(:) + framesyncTime(:);
rho = delayEst(use)*c;
% Satellite clock and group delay: add them only if the signal contains the
% satellite clock offset (receiver-common.md § Satellite clock and group-delay correction)
```

Satellite ECEF positions come from the decoded config via the GPS-specific
helper (not a RINEX timetable):

```matlab
% timeofweek = HOWTOW*6 + 6: the synchronizer returns the previous subframe
[satpos,satvel] = HelperGNSSSatelliteStates(deccfg1(isFullDataDecoded), GPSWeek(1), timeofweek(1));
rxposest = receiverposition(rho(isFullDataDecoded), satpos)   % [lat lon alt]
% then check the post-fit residuals (receiver-common.md § Check the post-fit residuals)
estRxPosNED   = lla2ned(rxposest,[rxlat,rxlon,rxalt],'ellipsoid');
distanceError = vecnorm(estRxPosNED);
```

## Short-run `.mat` fallback

For runs shorter than `minStepsForPosEst`, the example loads
`receiverPositionProperties.mat` (`rho`, `satpos` from an earlier full 50 s run)
and solves with those. The printed fix is therefore stored, not estimated from
this run's samples. Valid only for the default RINEX + `[39.021,-76.827,19]`
receiver; the example warns otherwise.

```matlab
if rxcntr <= minStepsForPosEst
    load receiverPositionProperties;      % supplies rho, satpos for default config
    isFullDataDecoded = true(length(rho),1);
end
```

## GPS receiver gotchas

1. **This chain uses the Helper tracker, not `gnssSignalTracker`.**
   `HelperGPSCACodeCarrierTracker` returns 7 outputs including the code NCO
   (`dnco`), which is the tracking-delay observable for the pseudorange. The
   built-in `gnssSignalTracker` (used for NavIC) returns `[integWave,trackInfo]`
   instead — different observable extraction. Do not mix the two contracts.

2. **Acquire once, then hold.** Acquisition runs on a single step (`performInitSync`
   flips to 0). Re-acquiring every step is wrong and expensive.

3. **Read `accuDelay` at the last decoded subframe, not the last step.** The
   tracking observable is sampled at the step where the last subframe decoded
   (`prev_cntr` in the example), not the final loop iteration. Take that step
   from a satellite that is still locked.

4. **Frame sync with `gnssFrameSynchronizer(SignalType="GPS-LNAV")`.** It
   returns the previous subframe, so the time of week for satellite positions is
   `HOWTOW*6 + 6`. The R2026b example uses its own frame-sync helper instead;
   that helper is being removed in a later release, so do not copy it.

5. **Drop satellites that lost lock before the fix epoch.** A satellite whose
   last subframe did not decode still has ephemeris from earlier subframes, but
   its code NCO at the fix epoch is garbage and moves the fix by kilometers
   (receiver-common.md § Use only satellites that are still locked at the fix).

6. **Position needs subframes 2 & 3 → ≥48.5 s of signal.** A 3 s run cannot
   decode full ephemeris; its fix is the bundled `.mat`. The full run takes about
   30 minutes, so warn the user before starting one, and run it in the
   background.

----

Copyright 2026 The MathWorks, Inc.

----

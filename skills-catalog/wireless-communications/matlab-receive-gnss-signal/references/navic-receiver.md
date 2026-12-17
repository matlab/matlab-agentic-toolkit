# NavIC L5 / S Receiver Chain

Acquisition and tracking with the built-in `gnssSignalAcquirer` and
`gnssSignalTracker` (`"NavIC L5 C/A"`, `"NavIC S C/A"`), then bit sync, frame sync,
data decode and position. Pattern from
`shared_nav_satcom/EndtoEndNavICConstellationSimulationExample`. NavIC L1-SPS is a
different signal with a different chain: see `references/navic-l1-receiver.md`.

## Helper and data files

From `shared_nav_satcom/EndtoEndNavICConstellationSimulationExample`:
`HelperGNSSFrameSynchronize.m`, `HelperNavICDataDecode.m`, `HelperNavICConfig.m`,
`HelperGNSSConvertTime.m` and `NavICreceiverPositionProperties.mat`. The
satellite-position timetable takes its variable names from the example's NavIC
RINEX table (`IITK00IND_R_20243400400_01H_MN.rnx`, read with `rinexread`).

## Parameters (from the example)

```matlab
WaveformType = "NavIC L5";        % or "NavIC S"
simulationDuration = 3;           % s (short run; use >=60 for a live fix)
fs = 10e6;                        % Hz
stepTime = 1e-3;                  % 1 ms processing chunk
numSteps = simulationDuration/stepTime + 1;

rxWaitTime = 149;                 % ms — NavIC delay ~120 ms
maxNumTrackingChannels = 8;
PLLNoiseBW = 90; FLLNoiseBW = 4; DLLNoiseBW = 3;   % Hz
numBitsForBitSync = 100;
numWaitingStepsForBitSync = 20*numBitsForBitSync;
numCACodeBlocksPerBit = 20;       % 50 bps, 1 ms C/A block
chipRate = 1.023e6;
c = physconst("LightSpeed");

fc = 1176.45e6;                   % L5 (2492.028e6 for S)
```

## Acquisition (built-in `gnssSignalAcquirer`)

```matlab
sigAcquisition = gnssSignalAcquirer;
sigAcquisition.SampleRate = fs;
if strcmp(WaveformType,"NavIC L5")
    sigAcquisition.GNSSSignalType = "NavIC L5 C/A";
else
    sigAcquisition.GNSSSignalType = "NavIC S C/A";
end

[acqd,corrval] = sigAcquisition(iTxWave,1:14);        % NavIC PRN range 1–14
acqIdx = acqd.IsDetected == 1;
detectedSatTable = sortrows(acqd(acqIdx,:));
PRNIDsToSearch = detectedSatTable.PRNID;
numRxSat = numel(PRNIDsToSearch);
% require sum(acqIdx) > 3 to proceed
```

## Tracking (built-in `gnssSignalTracker`)

Unlike the GPS Helper tracker, the built-in returns `[integWave, trackInfo]`:

```matlab
sigTracker = gnssSignalTracker(GNSSSignalType=sigAcquisition.GNSSSignalType, ...
    SampleRate=fs, PLLNoiseBandwidth=PLLNoiseBW, FLLNoiseBandwidth=FLLNoiseBW, ...
    DLLNoiseBandwidth=DLLNoiseBW);
sigTracker.PRNID                 = PRNIDsToSearch;
sigTracker.InitialFrequencyOffset= detectedSatTable.FrequencyOffset;
sigTracker.InitialCodePhaseOffset= detectedSatTable.CodePhaseOffset;

% Per step (all channels):
[trackedWave(rxistep,:),trackInfo(rxistep)] = sigTracker(iTxWave);
```

`trackInfo` fields: `PhaseError/Estimate`, `FrequencyError/Estimate`,
`DelayError`, `DelayEstimate`.

## Bit sync, frame sync, data decode

```matlab
% Bit sync (once, per satellite)
[bitlocation(isat),numtr] = gnssBitSynchronize( ...
    imag(trackedWave(1:numWaitingStepsForBitSync,isat)), numCACodeBlocksPerBit);
rxSamples{isat} = trackedWave(bitlocation(isat):end,isat);

% Frame sync + decode: average 20 blocks/bit → symbols → HelperGNSSFrameSynchronize
avgSym = mean(reshape(rxSamples{isat}(1:end-mod(sampleCntr(isat),numCACodeBlocksPerBit)), ...
    numCACodeBlocksPerBit,[]));
rxSyms = imag(avgSym.') < 0;
[rxSyms,SFstartIdx] = HelperGNSSFrameSynchronize(rxSyms, WaveformType);
if SFstartIdx
    [rxNavConfig,crcError] = HelperNavICDataDecode(syncRxSyms, rxNavConfig);
    satSFstartIdx(isat) = SFstartIdx;
end
```

NavIC subframe = 600 symbols; sync code
`[1 1 1 0 1 0 1 1 1 0 0 1 0 0 0 0]`. Needs ≥4 satellites frame-synced.

## Pseudorange assembly and position

NavIC delay = acquisition + bit-sync + frame-sync − tracking (same four-term
structure as GPS):

```matlab
codeOffsetTime     = sigTracker.InitialCodePhaseOffset(1:numSat)/chipRate;
trackingOffsetTime = trackInfo(rxistep).DelayEstimate/chipRate;
bitsyncTime   = (bitlocation(1:numSat)-1)*1e-3;
framesyncTime = (satSFstartIdx-1)*numCACodeBlocksPerBit*1e-3;
delayEst = codeOffsetTime + bitsyncTime + framesyncTime - trackingOffsetTime';
rho = delayEst*c;
```

Satellite positions use a RINEX-style timetable + `gnssconstellation`:

```matlab
eph = rxNavConfig.Ephemeris; clock = rxNavConfig.Clock;
IRNWeek = rxNavConfig.TOWC.WN + 2*1024;                 % week rollover
towc    = rxNavConfig.TOWC.TOWC + 1;
Time = HelperGNSSConvertTime(IRNWeek, clock.t_oc);
rxtimetable = timetable(Time, eph.PRNID, clock.a_f0, ..., IRNWeek, clock.T_GD);
rxtimetable.Properties.VariableNames = [navicData.Properties.VariableNames(1:21) {'IRNWeek'} {'TGD'}];
transmissionTime = HelperGNSSConvertTime(IRNWeek, towc*12);   % subframe = 12 s

satpos = zeros(numSat,3);
for isat = 1:numSat
    satpos(isat,:) = gnssconstellation(transmissionTime(isat), rxtimetable(isat,:));
end
[rxposest,~,hdop,vdop] = receiverposition(rho, satpos);
distanceError = vecnorm(lla2ned(rxposest,[rxlat rxlon rxalt],"ellipsoid"));
```

## Short-run `.mat` fallback

```matlab
if simulationDuration < 60
    load NavICreceiverPositionProperties;   % observables from a full 60 s run
    nxtState = "pos-estimate";
end
```

Valid only for the default RINEX + `[28.6329,77.2195,100]` (Delhi); warns
otherwise.

**The check is on the configured `simulationDuration`, not on what was decoded.**
The example computes `rho` from the samples after the loop when at least four
satellites are frame-synced and `sampleCntr >= 4*numStepsPerSF` (four 12 s
subframes), and then the `simulationDuration < 60` block loads the stored `rho`
and `satpos` over it. Any run under 60 s therefore reports the stored fix, even
one that decoded enough. To report a fix from the samples, either run ≥ 60 s or
gate the fallback on the decode, as the Galileo example does (fewer than four
satellites with ephemeris).

## When the example computes a fix

Once, after the transmit-receive loop, not inside it. There is no position
track.

## The fix from the samples does not work in R2026b

Measured 2026-11-16 (R2026b Update 2), `.mat` removed so the example must use
its own decode: at the default Delhi position with `simulationDuration = 62`
(800 s of wall clock) it detects and frame-syncs PRN 2 6 9 10, but the fix is
**3,148 km** off (altitude about −998 km). At Mumbai it is 3,254 km off. The
decoded `rxNavConfig.TOWC.TOWC` and `rxNavConfig.TOWC.WN` are 0 for every
satellite, so `transmissionTime` and the satellite positions are wrong. The
shipped short run hides this, because any run under 60 s loads the stored
`.mat`.

- Do not present a NavIC L5/S position from this chain as working. Acquisition,
  tracking, bit sync and frame sync work; the decode-to-position step does not.
- If the user needs a NavIC fix from the samples, use NavIC L1
  (`references/navic-l1-receiver.md`), whose chain fixes from the samples (12–57 m in the runs measured so far).
- If you debug it, start at the decoded `TOWC` and `WN`.

## NavIC receiver gotchas

1. **Uses the built-in `gnssSignalTracker`** (`[integWave,trackInfo]`), unlike
   the GPS chain's Helper tracker. The tracking observable is
   `trackInfo(rxistep).DelayEstimate`, not an NCO output.

2. **PRN search range is 1–14** (NavIC constellation size), not 1–32.

3. **Subframe = 12 s, needs ~60 s for a live fix.** Use the bundled `.mat` for
   short runs.

4. **`gnssconstellation`/`receiverposition` require Navigation Toolbox**, as does
   the `rinexread` call that supplies the timetable variable names.

5. **NavIC L1 is a different signal** (BOC, 10 ms codes, pilot channel, LDPC
   frames). Do not apply the L5/S chain to it. Use
   `references/navic-l1-receiver.md`.

----

Copyright 2026 The MathWorks, Inc.

----

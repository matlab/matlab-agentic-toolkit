# NavIC L1-SPS Receiver Chain

Acquisition and tracking with the **example helpers** `HelperGNSSSignalAcquirer`
and `HelperGNSSSignalTracker` (`"NavIC L1P"` pilot, `"NavIC L1D"` data), then
frame sync with the built-in `gnssFrameSynchronizer` (`SignalType="NavIC-L1"`),
L1 navigation decode and position. Pattern from
`shared_nav_satcom/NavICL1ReceiverPositioningExample` (R2026b or later). This is
a different signal from NavIC L5/S (`references/navic-receiver.md`): BOC(1,1)
data and pilot, 10 ms codes, a pilot overlay code and LDPC-coded 18 s frames.

## Prerequisites

1. **R2026b or later.** `gnssFrameSynchronizer` and `navicWaveformGenerator`
   are new in R2026b.
2. **The NavIC L1 support files.** `navicL1Codes`, which the Helper acquirer
   and tracker and `navicWaveformGenerator` call, needs `L1Dataset.zip`
   (spreading-code initial conditions and LDPC matrices) unzipped into `prefdir`.
   The download requires accepting the NavIC L1 ICD Terms of Use. **Do not
   write your own check or error message for it.** MATLAB raises its own error,
   `satcom:navicL1Codes:InitialConditionsNotFound`, with the Terms of Use
   notice and a download link, from `navicL1Codes`, from the first call (not
   the construction) of `HelperGNSSSignalAcquirer`/`HelperGNSSSignalTracker`
   with a NavIC L1 type, and from `setup` of the generator. To raise it before
   any processing, set up the generator first, as the example does:

   ```matlab
   navicWaveObj = navicWaveformGenerator(SignalType="L1-SPS", InitialTime=0, SampleRate=fs);
   setup(navicWaveObj,0);
   release(navicWaveObj);   % unlock so PRNID can be set
   ```

   If it errors, show the user MATLAB's message and stop. **The user accepts
   the terms and downloads the file, not you.** Checked in R2026b
   (2026-11-17) with an empty `prefdir`: all three calls raise the same error,
   and nothing is downloaded.

3. **Helpers from this example, in their own folder** (see Gotcha 2 below):
   `HelperGNSSSignalAcquirer.m`, `HelperGNSSSignalTracker.m`,
   `HelperNavICDataDecode.m`, `HelperNavICSatelliteStates.m`,
   `HelperGNSSConvertTime.m`, and `NavICL1ReceiverPositionProperties.mat` for the
   short-run fallback. To reproduce the example's own simulated signal, also copy
   `HelperGNSSChannel.m`, `HelperNavICDataEncode.m`, `HelperNavICRINEX2Config.m`,
   `HelperAddNavICSatellite.m`, `HelperNavICConfig.m` and
   `IITK00IND_R_20243400400_01H_MN.rnx`.

## Parameters (from the example)

```matlab
fs = 10e6;                         % Hz
fc = 1575.42e6;                    % L1
codeLen = 10230; chipRate = 1.023e6;
oneCodeDuration = codeLen/chipRate;      % 10 ms: one processing step
bitRate = 100;                           % symbols/s
numCodeBlocksPerBit = (1/bitRate)/oneCodeDuration;   % = 1: one code per symbol
stepTime = oneCodeDuration;
rxWaitTime = 149e-3;               % s, about the NavIC propagation delay
PLLNoiseBW = 30; FLLNoiseBW = 4; DLLNoiseBW = 1;    % Hz
c = physconst("LightSpeed");
```

## Acquisition (pilot channel, Helper acquirer)

```matlab
sigAcquisition = HelperGNSSSignalAcquirer(GNSSSignalType="NavIC L1P", ...
    SampleRate=fs, FrequencyRange=[-5e3 5e3], FrequencyResolution=50);

% Input: exactly 20 ms (two 10 ms codes)
[acqd,corrval] = sigAcquisition(rxWaveform(1:round(fs*20e-3)), 1:14);
detectedSatTable = sortrows(acqd(acqd.IsDetected == 1,:));
PRNIDsToSearch = detectedSatTable.PRNID;
numRxSat = numel(PRNIDsToSearch);
% require numRxSat > 3 for a position fix
```

The example searches PRN 1–14. `navicL1Codes` accepts PRN 1–64.

## Tracking (two Helper trackers: pilot and data)

```matlab
sigTrkType = ["NavIC L1P","NavIC L1D"];      % index 1 = pilot, 2 = data
sigTracker = cell(1,2);
for idx = 1:2
    sigTracker{idx} = HelperGNSSSignalTracker(GNSSSignalType=sigTrkType(idx), ...
        SampleRate=fs, PLLNoiseBandwidth=PLLNoiseBW, ...
        FLLNoiseBandwidth=FLLNoiseBW, DLLNoiseBandwidth=DLLNoiseBW);
    sigTracker{idx}.InitialFrequencyOffset = detectedSatTable.FrequencyOffset;
    sigTracker{idx}.InitialCodePhaseOffset = detectedSatTable.CodePhaseOffset;
    sigTracker{idx}.PRNID = PRNIDsToSearch;
end

% Per 10 ms step (all channels), both trackers on the same samples:
for idx = 1:2
    [trackedWave{idx}(rxistep,:), trackInfo{idx}(rxistep)] = ...
        sigTracker{idx}(rxWaveform(stepIdx));           % stepIdx: fs*10e-3 samples
end
```

Each tracker output sample is one symbol (one code per symbol), so there is
**no bit-sync stage**. The symbol is `imag()` of the tracker output.

## Frame sync and decode

```matlab
syncFrame = cell(1,numRxSat);
for isat = 1:numRxSat
    syncFrame{isat} = gnssFrameSynchronizer(SignalType="NavIC-L1", ...
        PRNID=PRNIDsToSearch(isat));
end

% Streaming: one data symbol and one pilot symbol per call. Data first, then pilot.
for k = 1:numel(dataSyms)
    alignedFrame = syncFrame{isat}(dataSyms(k), pilotSyms(k));
    if ~isempty(alignedFrame)                       % one full 1800-symbol frame
        s = info(syncFrame{isat});
        syncIdx(isat) = s.SyncIndex;
        [rxNavConfig,crcError] = HelperNavICDataDecode(alignedFrame, ...
            rxNavConfig, "NavIC L1-SPS");           % the signal type is required
    end
end
% dataSyms = imag(trackedWave{2}(:,isat)); pilotSyms = imag(trackedWave{1}(:,isat))
```

The frame is 1800 symbols = 18 s. Proceed to position when
`height(rxNavConfig.Ephemeris) > 3`.

## Pseudorange assembly and position

NavIC L1 delay has **three terms, like Galileo: acquisition code phase,
frame sync and tracking. There is no bit-sync term.** Use the pilot tracker
(`sigTracker{1}`, `trackInfo{1}`) for the code observables:

```matlab
validSatIdx = find(syncIdx(1:numRxSat) > 0);
codeOffsetTime     = sigTracker{1}.InitialCodePhaseOffset(validSatIdx)/chipRate;
trackingOffsetTime = trackInfo{1}(rxistep).DelayEstimate(validSatIdx)/chipRate;
% SyncIndex wrapped to +/- half a frame (900 symbols), then to seconds
frameSyncTime = (mod(syncIdx - 1 + 900,1800) - 900 + 1)*numCodeBlocksPerBit*oneCodeDuration;
delayEst = codeOffsetTime + frameSyncTime.' - trackingOffsetTime';
rho = delayEst*c;
```

Satellite positions come from the **decoded** ephemeris through
`HelperNavICSatelliteStates`, not `gnssconstellation`. The decoder returns
angles in semicircles and the semi-major axis as an offset from
`A_ref = 42164200` m, so convert first:

```matlab
eph = sortrows(rxNavConfig.Ephemeris,"PRNID","ascend");
A_ref = 42164200;
rxNavDataTT = timetable(eph.TimeStamp, sqrt(eph.delta_A + A_ref), eph.A_dot, ...
    eph.delta_n_0*pi, eph.delta_n_dot*pi, eph.M_o*pi, eph.e, eph.AOP*pi, ...
    eph.i_0*pi, eph.IDOT*pi, eph.C_is, eph.C_ic, eph.C_rs, eph.C_rc, ...
    eph.C_us, eph.C_uc, eph.RateOfRAAN*pi, eph.omega_o*pi);
rxNavDataTT.Properties.VariableNames = ["sqrtA" "A_DOT" "Delta_n0" "Delta_n0_dot" ...
    "M0" "Eccentricity" "omega" "i0" "IDOT" "Cis" "Cic" "Crs" "Crc" "Cus" "Cuc" ...
    "OMEGA_DOT" "OMEGA0"];
% Week number + 1024 (one rollover); time = ITOW*7200 + TOI*18 s
tTx = HelperGNSSConvertTime(max(eph.WN) + 1024, max(eph.ITOW)*7200 + max(eph.TOI)*18);
satpos = HelperNavICSatelliteStates(tTx, rxNavDataTT);
[rxposest,~,hdop,vdop] = receiverposition(rho, satpos);    % Navigation Toolbox
```

## Short-run `.mat` fallback

The example's default run is 2 s. With fewer than `minTimeForPosEst = 18` s of
steps it loads `NavICL1ReceiverPositionProperties` (`rho`, `satpos`) and prints
`[17.3618° 78.4748° 15 m]` with 12.02 m error. In a 2 s run that fix comes from
the file, not from the samples. The file is valid only for the default RINEX file
and `rxPos = [17.361786 78.474774 25]`.

**A fix from the samples needs about 18 s of signal: one full 1800-symbol frame
on four satellites.** The example's warning text says 37 s, but the receiver
fixes earlier. Measured on R2026b (2026-11-16): a 40 s run of the example
(`simulationDuration = 40`, `.mat` removed) took 674 s of wall clock and
estimated positions inside the loop twice:

| Signal time | Fix from the samples | Error |
|-------------|----------------------|-------|
| 18 s (first frame) | `[17.3618° 78.4748° 15 m]` | 12.02 m (the same as the stored file) |
| 36 s (second frame) | `[17.3620° 78.4748° -28 m]` | 57.05 m |

The second fix is worse, mostly in altitude. The cause has not been
investigated. Report the error of each fix; do not assume a longer run is more
accurate.

## When the example computes a fix

At frame boundaries only: the receiver enters `synchronization and data-decode`
when every satellite has 1800 new symbols (18 s), and goes on to `pos-estimate`
when `height(rxNavConfig.Ephemeris) > 3`. After each fix it goes back to
tracking, so fixes come every 18 s (18 s, 36 s, ...). A run of 18–35 s gives one
fix. All satellites share one transmission time, built from `max(eph.WN)`,
`max(eph.ITOW)` and `max(eph.TOI)`, which is coarser than Galileo's
per-satellite propagation from the decoded TOW.

## NavIC L1 receiver gotchas

1. **The built-ins do not take NavIC L1 in R2026b.** `gnssSignalAcquirer` and
   `gnssSignalTracker` reject `"NavIC L1CP"`/`"NavIC L1CD"`. Use the Helper
   objects with `"NavIC L1P"`/`"NavIC L1D"` (the Helper names, no `C`).
2. **Same-named helpers differ between examples.** This example's
   `HelperGNSSSignalAcquirer`/`HelperGNSSSignalTracker` accept NavIC L1D/L1P;
   the Galileo example's copies do not, and its `HelperNavICDataDecode` differs
   from the L5/S example's copy. Copying two examples' helpers into one folder
   silently overwrites one set. Keep each chain's helpers in its own folder.
3. **Support file and Terms of Use.** No code generation, acquisition or
   tracking works until `L1Dataset.zip` is in `prefdir`. Let MATLAB's own error
   report it (Prerequisites, item 2). Never download it or accept the terms
   for the user.
4. **Pass `"NavIC L1-SPS"` to `HelperNavICDataDecode`.** It defaults to
   `"NavIC L5-SPS"` and decodes the L1 frame as L5.
5. **10 ms steps and a 20 ms acquisition block.** Not the 1 ms of L5/S and GPS
   C/A. One tracker output = one symbol; no `gnssBitSynchronize`.
6. **Frame sync needs pilot and data together,** data symbols first:
   `sync(dataSym, pilotSym)`. It returns an empty vector until a full 1800-symbol
   frame is aligned.
7. **No bit-sync term in the pseudorange,** and wrap `SyncIndex` to ±900 symbols
   before converting to time.
8. **Week rollover is +1024** here, not the `2*1024` of the L5/S chain.

----

Copyright 2026 The MathWorks, Inc.

----

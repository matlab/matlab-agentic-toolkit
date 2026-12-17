# QZSS L1C/A and L1C/B Receiver Chain

Acquisition and tracking with the **example helpers** `HelperGNSSSignalAcquirer`
and `HelperGNSSSignalTracker` (`"QZSS C/A"` or `"QZSS C/B"`), then bit sync with
`gnssBitSynchronize`, frame sync with the built-in
`gnssFrameSynchronizer(SignalType="GPS-LNAV")`, LNAV decode with
`HelperGPSLNAVDataDecode` and position. Pattern from
`shared_nav_satcom/QZSSReceiverPositioningExample` (R2026b or later). QZSS L1C/A
and L1C/B carry a GPS-compatible LNAV message, so after tracking the chain is the
GPS L1 C/A one (`references/gps-receiver.md`), with QZSS PRNs and QZSS orbits.

## Prerequisites

1. **R2026b or later** for `gnssFrameSynchronizer` and this example's helpers.
2. **Helpers from this example, in their own folder** (Gotcha 2):
   `HelperGNSSSignalAcquirer.m`, `HelperGNSSSignalTracker.m`,
   `HelperGPSLNAVDataDecode.m`, `HelperGPSLNAVWordDecode.m`,
   `HelperGNSSSatelliteStates.m`, `HelperGNSSConvertTime.m`, and
   `QZSSReceiverPositionProperties.mat` for the short-run fallback. To reproduce the
   example's simulated signal, also copy `HelperQZSSWaveformGenerator.m`,
   `HelperGNSSChannel.m`, `HelperGPSNAVDataEncode.m`,
   `HelperGPSNavigationConfig.m`, `HelperQZSSRINEX2Config.m`,
   `HelperAddQZSSSatellite.m` and `BRDC00IGS_R_20261480000_01D_MN.rnx`.

## Parameters (from the example)

```matlab
WaveformType = "L1C/A";            % or "L1C/B"
fs = 8e6;                          % Hz
fc = 1575.42e6;                    % L1
codeLen = 1023; chipRate = 1.023e6;
oneCodeDuration = codeLen/chipRate;        % 1 ms: one processing step
bitRate = 50;
numCodeBlocksPerBit = (1/bitRate)/oneCodeDuration;   % 20
subframeDuration = 6;                      % s (LNAV subframe)
numStepsPerSubframe = subframeDuration/oneCodeDuration;   % 6000
rxWaitTime = 150e-3;                       % s
PLLNoiseBW = 30; FLLNoiseBW = 4; DLLNoiseBW = 1;    % Hz
numBitsForBitSync = 100;
numWaitingStepsForBitSync = numCodeBlocksPerBit*numBitsForBitSync;   % 2000 steps
c = physconst("LightSpeed");
```

## PRN numbering

QZSS L1C/A and L1C/B PRNs are **193–202**. The acquirer accepts QZSS C/A PRNs
183–202, but 183–192 are L1S IDs, not ranging satellites. RINEX lists QZSS
satellites as `J01`, `J02`, ..., which `rinexread` returns as `SatelliteID` 1,
2, .... Add 192 to get the PRN the acquirer, tracker and waveform generator
expect. Search `193:202`, not `1:32`.

## Acquisition and tracking (Helper objects)

```matlab
sigType = "QZSS C/A";              % "QZSS C/B" for L1C/B
sigAcquisition = HelperGNSSSignalAcquirer(GNSSSignalType=sigType, ...
    SampleRate=fs, FrequencyRange=[-5e3 5e3], FrequencyResolution=50);

[acqd,corrval] = sigAcquisition(rxWaveform(1:round(fs*1e-3)), 193:202);   % one 1 ms block
det = acqd(acqd.IsDetected == 1,:);
PRNIDsToSearch = det.PRNID.';
% require >= 4 detected for a position fix

sigTracker = HelperGNSSSignalTracker(GNSSSignalType=sigType, SampleRate=fs, ...
    PLLNoiseBandwidth=PLLNoiseBW, FLLNoiseBandwidth=FLLNoiseBW, ...
    DLLNoiseBandwidth=DLLNoiseBW);
sigTracker.PRNID = PRNIDsToSearch;
sigTracker.InitialFrequencyOffset = det.FrequencyOffset;
sigTracker.InitialCodePhaseOffset = det.CodePhaseOffset;

% Per 1 ms step (all channels):
[trackedWave(rxistep,1:numSat), trackInfo(rxistep)] = sigTracker(rxWaveform(stepIdx));
```

The built-in `gnssSignalAcquirer`/`gnssSignalTracker` also accept `"QZSS C/A"`
(not `"QZSS C/B"`), which is enough for signal-level acquire and track. The
positioning example uses the Helper objects for both signals.

## Bit sync, frame sync and LNAV decode

```matlab
% Bit sync once per satellite, after 2000 steps (100 bits)
bitStart(isat) = gnssBitSynchronize(imag(trackedWave(1:numWaitingStepsForBitSync,isat)), ...
    numCodeBlocksPerBit);
buf{isat} = trackedWave(bitStart(isat):rxistep,isat);

% One frame synchronizer per satellite (GPS LNAV format)
framesync{isat} = gnssFrameSynchronizer(SignalType="GPS-LNAV");

% Every 6000 buffered steps (one subframe): average 20 blocks per bit, then sync
samples = buf{isat}(end-numStepsPerSubframe+1:end);
bits = imag(mean(reshape(samples,numCodeBlocksPerBit,[]))) < 0;
rxsubframes = framesync{isat}(bits(:));
if ~isempty(rxsubframes)
    s = info(framesync{isat});
    syncidx(isat) = s.SyncIndex;
    deccfg{isat}.PRNID = PRNIDsToSearch(isat);
    deccfg{isat} = HelperGPSLNAVDataDecode(rxsubframes, deccfg{isat});
end
```

A satellite is fully decoded when `deccfg{isat}` has `WeekNumber`,
`ReferenceTimeOfEphemeris`, `SemiMajorAxisLength`, `Eccentricity` and the other
orbit fields (subframes 1–3). Proceed when at least four are and
`rxistep >= 48.5/oneCodeDuration`.

## When the example computes a fix

Once. The decode-and-position check runs only in the `data-decode` state, which
the receiver enters at subframe boundaries (every 6000 steps = 6 s). The first
boundary after the 48.5 s threshold falls at step 54013, about 54.2 s of signal.
After the fix it sets `nxtState = "exit"` and stops.

**A run of 48.5–54 s produces no fix and no message.** It has passed the
threshold, so the `.mat` fallback does not run either. Measured on R2026b
(2026-11-16, L1C/B, `.mat` removed): a 52 s run decoded all five satellites,
ended at step 51851 and printed nothing; a 56 s run printed the fix at step 54013.
Use at least 55 s, as the example's warning says.

## Pseudorange and position

Four terms, as for GPS L1 C/A. The example adds the decoded satellite clock and
group delay; whether that applies depends on the signal
(`references/receiver-common.md` § Satellite clock and group-delay correction):

```matlab
codeOffsetTime     = det.CodePhaseOffset(1:numSat)/chipRate;
trackingOffsetTime = [trackInfo(rxistep).DelayEstimate]/chipRate;
bitsyncTime   = (bitStart(1:numSat)-1)*oneCodeDuration;
framesyncTime = (syncidx(1:numSat)-1)*numCodeBlocksPerBit*oneCodeDuration;
delayEst = codeOffsetTime(:) - trackingOffsetTime(:) + bitsyncTime(:) + framesyncTime(:);
rho = delayEst(syncidx(1:numSat) ~= 0)*c;

% Per satellite: tow = HOWTOW*6; clock correction from the decoded message,
% only if the signal contains the satellite clock offset
dt = tow(isat) - deccfg{isat}.ReferenceTimeOfEphemeris;
clk = deccfg{isat}.SVClockCorrectionCoefficients;          % [af0 af1 af2] if decoded
rho(isat) = rho(isat) + (clk(1) + clk(2)*dt + clk(3)*dt^2 + deccfg{isat}.GroupDelayDifferential)*c;

% Satellite positions from the DECODED ephemeris. TOW + 6 s: the frame
% synchronizer returns the previous subframe.
satpos = HelperGNSSSatelliteStates(deccfg(isFullDataDecoded), max(GPSWeek), max(tow)+6);
[rxposest,~,hdop,vdop] = receiverposition(rho(isFullDataDecoded), satpos);   % Navigation Toolbox
```

## Short-run `.mat` fallback

The example's default run is 2 s. With fewer than `48.5/stepTime` steps it loads
`QZSSReceiverPositionProperties` (`rho`, `satpos` from a full run) and prints
`[30.5565°, 131.0155°, 86 m]` with 9.07 m error. That fix comes from the file,
not from the samples. It is valid only for the default RINEX file and
`rxpos = [30.556498 131.015424 86.164818]`.

A fix from the samples needs about 55 s of signal (see the previous section).
Measured on R2026b with `WaveformType = "L1C/B"` and the `.mat` removed: the 56 s
run took 773 s of wall clock, detected PRN 194 195 196 199 200 and estimated
`[30.5565°, 131.0155°, 89 m]` with **7.75 m** error, from the samples. The default
2 s L1C/A run takes 27 s and prints the stored 9.07 m.

## QZSS receiver gotchas

1. **PRN = RINEX satellite number + 192.** Search 193–202. Searching 1–32 finds
   nothing, and passing the RINEX number to the generator or tracker uses the
   wrong code.
2. **Same-named helpers differ between examples.** In R2026b this example's
   `HelperGNSSSignalAcquirer`/`HelperGNSSSignalTracker` are identical to the
   NavIC L1 example's and accept `"QZSS C/B"`; the Galileo example's copies do
   not. Its `HelperGNSSSatelliteStates`, `HelperGPSLNAVDataDecode` and
   `HelperGPSLNAVWordDecode` are identical to the GPS example's. Keep each
   chain's helpers in its own folder anyway.
3. **`"QZSS C/B"` is Helper-only.** The built-ins take `"QZSS C/A"` only.
4. **Bit-sync term is present** (20 code blocks per bit, as for GPS C/A), unlike
   NavIC L1 and Galileo.
5. **Frame sync uses `"GPS-LNAV"`**, not a QZSS signal type, and is fed hard bits
   one 6 s subframe at a time.
6. **Use TOW + 6 s for satellite positions,** because the frame synchronizer
   returns the previous subframe.
7. **The fix is gated on 6 s subframe boundaries.** The first chance after
   48.5 s is at about 54.2 s; a 48.5–54 s run ends with no fix and no warning.
   Plan for ≥ 55 s.
8. **The example zeroes the satellite clock terms in its simulated signal**
   (`SVClockCorrectionCoefficients = [0 0 0]`, `GroupDelayDifferential = 0`), so
   there the correction is zero either way. For any other signal, decide whether
   it applies from how the signal was made, or from the post-fit residuals
   (`references/receiver-common.md` § Satellite clock and group-delay
   correction).

----

Copyright 2026 The MathWorks, Inc.

----

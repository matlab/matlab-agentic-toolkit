# OFDM Pilots and Channel Estimation — Reference

For fading channel configuration details (Rayleigh/Rician setup, Doppler, path delays), see `ofdm-fading-channel.md`.

## Which Approach to Use

- **R2026a and later**: Prefer `ofdmPilotConfig` + `ofdmChannelEstimate` — flexible time-frequency pilot placement, no wasted subcarriers on non-pilot symbols, built-in LS estimation with denoising/interpolation.
- **R2023a–R2025b**: Use `pilotIdx` argument to `ofdmmod`/`ofdmdemod` — simpler setup, pilots on fixed subcarrier positions across all symbols.

## Pilot Insertion with ofdmmod/ofdmdemod (pilotIdx Workflow)

**Note:** The `pilotIdx` approach reserves pilot subcarrier positions for **all** symbols. To insert pilots only on specific symbols (e.g., symbols 2 and 8 out of 14), set the pilot values to zero on non-pilot symbols:

```matlab
pilots = zeros(length(pilotIdx), nSym);
pilots(:, [2 8]) = pskmod(zeros(length(pilotIdx), 2), 4, InputType="integer");
```

Those subcarrier positions still carry zero energy on non-pilot symbols (no data there). To place **data on pilot positions in non-pilot symbols**, use the R2026a `ofdmPilotConfig` workflow (full grid approach) described below.

```matlab
nFFT = 64;  cpLen = 16;
nullIdx = [1:6, 33, 60:64].';
pilotIdx = [12; 26; 40; 54];
nDataSC = nFFT - length(nullIdx) - length(pilotIdx);  % 48
nActiveSC = nFFT - length(nullIdx);  % 52 (data + pilots)
M = 16;  nSym = 100;  snr_sc = 15;  % dB

% Modulate data
data = randi([0 M-1], nDataSC, nSym);
modData = qammod(data, M, UnitAveragePower=true, InputType="integer");

% QPSK pilots (same for all symbols)
pilots = pskmod(zeros(length(pilotIdx), nSym), 4, InputType="integer");

% OFDM modulate (6 arguments: data, nFFT, cpLen, nullIdx, pilotIdx, pilots)
txSig = ofdmmod(modData, nFFT, cpLen, nullIdx, pilotIdx, pilots);

% Add noise (power based on nActiveSC, which includes pilots)
sigPow = 10*log10(nActiveSC / nFFT^2);
snr_wb = convertSNR(snr_sc, "snrsc", "snr", ...
    FFTLength=nFFT, NumActiveSubcarriers=nActiveSC);
rxSig = awgn(txSig, snr_wb, sigPow);

% Demodulate (returns data and pilots separately)
symOffset = cpLen;
[rxData, rxPilots] = ofdmdemod(rxSig, nFFT, cpLen, symOffset, nullIdx, pilotIdx);

% Demod
demodData = qamdemod(rxData, M, UnitAveragePower=true, OutputType="integer");
[~, ber] = biterr(data(:), demodData(:));
```

## Perfect CSI Equalization (with Pilots for Phase Tracking)

When path gains are known (simulation), use `ofdmChannelResponse` for equalization and pilots for residual phase tracking:

```matlab
nFFT = 64;  cpLen = 16;
nullIdx = [1:6, 33, 60:64].';
pilotIdx = [12; 26; 40; 54];
nDataSC = nFFT - length(nullIdx) - length(pilotIdx);
nActiveSC = nFFT - length(nullIdx);
activeIdx = setdiff((1:nFFT).', nullIdx);  % for ofdmChannelResponse
M = 4;  nSym = 100;  snr_sc = 15;

% Transmit with pilots
data = randi([0 M-1], nDataSC, nSym);
modData = pskmod(data, M, InputType="integer");
pilots = pskmod(zeros(length(pilotIdx), nSym), 4, InputType="integer");
txSig = ofdmmod(modData, nFFT, cpLen, nullIdx, pilotIdx, pilots);

% Fading channel (see ofdm-fading-channel.md for configuration details)
channel = comm.RayleighChannel(SampleRate=1e6, ...
    PathDelays=[0 1e-6 2e-6], AveragePathGains=[0 -3 -6], ...
    MaximumDopplerShift=50, PathGainsOutputPort=true);
[fadedSig, pathGains] = channel(txSig);

% Add noise
sigPow = 10*log10(nActiveSC / nFFT^2);
snr_wb = convertSNR(snr_sc, "snrsc", "snr", ...
    FFTLength=nFFT, NumActiveSubcarriers=nActiveSC);
[rxSig, nVar] = awgn(fadedSig, snr_wb, sigPow);

% Demodulate
symOffset = cpLen;
[rxData, rxPilots] = ofdmdemod(rxSig, nFFT, cpLen, symOffset, nullIdx, pilotIdx);

% Channel response via ofdmChannelResponse
pathFilters = info(channel).ChannelFilterCoefficients;
H = ofdmChannelResponse(pathGains, pathFilters, nFFT, cpLen, activeIdx);
% H is [nActiveSC x nSym] — extract data subcarrier rows for equalization

% Data subcarrier indices within the active grid
dataRowIdx = setdiff(1:nActiveSC, find(ismember(activeIdx, pilotIdx)));
H_data = H(dataRowIdx, :);

% Equalize (reshape for time-varying channel, works for SISO and MIMO)
Ns = 1; Nr = 1;  % SISO: 1 stream, 1 receive antenna
nVar_sc = nVar * nFFT;  % frequency-domain noise variance
[eqData, csi] = ofdmEqualize(rxData, reshape(H_data, [], Ns, Nr), nVar_sc, Algorithm="mmse");

% Demodulate
demodData = pskdemod(eqData, M, OutputType="integer");
[~, ber] = biterr(data(:), demodData(:));
```

## Pilot-Based Channel Estimation (R2026a)

For practical systems without perfect CSI, use `ofdmPilotConfig` + `ofdmChannelEstimate`. This workflow uses a different grid structure — `nullIdx` contains only guard bands (not DC), and you build a full `[nActiveSC x nSym]` grid manually.

```matlab
nFFT = 64;  cpLen = 16;  nSym = 50;  M = 4;  snr_sc = 15;

% Guard-band-only nullIdx (DC is NOT included — it's an active grid position)
guardBands = [6; 5];
nullIdx = [1:guardBands(1), nFFT-guardBands(2)+1:nFFT].';
nActiveSC = nFFT - length(nullIdx);  % 53

% Pilot configuration (value-only form needs all 4 inputs; property assignment also works).
% The default pattern puts pilots on the DC subcarrier, so set a comb pattern that skips it:
% every 4th active subcarrier in every symbol. ofdmPilotGrid takes full-FFT bins (DC = nFFT/2+1).
pcfg = ofdmPilotConfig(nFFT, guardBands, nSym, 1);
pilotSC = setdiff(guardBands(1)+1:4:nFFT-guardBands(2), nFFT/2+1);
pcfg.PilotLocations = {ofdmPilotGrid(1, 1, pilotSC, 1:nSym)};
nPilots = size(pcfg.PilotLocations{1}, 3);
pcfg.PilotSymbols = {reshape(pskmod(randi([0 3], nPilots, 1), 4, pi/4), 1, 1, nPilots)};
validate(pcfg);

% Data resource elements: every grid position that is not a pilot and not DC.
% Select per element, not per subcarrier: the default pilot pattern can be
% block-type (pilots on all subcarriers of a few symbols), not comb-type.
[pSym, pLinIdx] = pilotSignal(pcfg);
dcActiveIdx = nFFT/2 + 1 - guardBands(1);  % DC in active grid
isData = true(nActiveSC, nSym);
isData(pLinIdx) = false;
isData(dcActiveIdx, :) = false;
nDataRE = nnz(isData);

% Build transmit grid [nActiveSC x nSym]
data = randi([0 M-1], nDataRE, 1);
modData = pskmod(data, M, InputType="integer");
txGrid = zeros(nActiveSC, nSym);
txGrid(isData) = modData;
txGrid(pLinIdx) = pSym;  % insert pilots; DC stays zero

% OFDM modulate (no pilotIdx argument — full grid passed directly)
txSig = ofdmmod(txGrid, nFFT, cpLen, nullIdx);

% Fading channel (see ofdm-fading-channel.md for configuration details)
channel = comm.RayleighChannel(SampleRate=1e6, ...
    PathDelays=[0 1e-6 2e-6], AveragePathGains=[0 -3 -6], ...
    MaximumDopplerShift=50);
fadedSig = channel(txSig);

% Add noise
sigPow = 10*log10(nActiveSC / nFFT^2);
snr_wb = convertSNR(snr_sc, "snrsc", "snr", ...
    FFTLength=nFFT, NumActiveSubcarriers=nActiveSC);
[rxSig, nVar] = awgn(fadedSig, snr_wb, sigPow);

% OFDM demodulate (no pilotIdx — returns full active grid)
symOffset = cpLen;
rxGrid = ofdmdemod(rxSig, nFFT, cpLen, symOffset, nullIdx);

% Channel estimation (rxSym must be 3-D: [nActiveSC x nSym x nRx])
hEst = ofdmChannelEstimate(reshape(rxGrid, nActiveSC, nSym, 1), pcfg, cpLen);

% Noise variance per RE: the known value, not nVarEst (see note below)
nVar_sc = nVar * nFFT;

% Equalize data subcarriers
rxData = rxGrid(isData);
hData = hEst(isData);
[eqData, csi] = ofdmEqualize(rxData, hData(:), nVar_sc, Algorithm="mmse");

% Demodulate
demodData = pskdemod(eqData, M, OutputType="integer");
[~, ber] = biterr(data(:), demodData(:));
```

**Noise variance with `ofdmChannelEstimate`:** do not pass its `nVarEst` output to `ofdmEqualize`. It is the residual of the pilot fit, not the noise. It is far too low (lowest for sparse pilots) and is multiplied by nRx, so MMSE behaves like ZF. Use the known `nVar_sc = nVar * nFFT` when the simulation may use it. Otherwise, measure the noise on the empty bins (guards, plus DC when it carries nothing):

```matlab
rxFull = ofdmdemod(rxSig, nFFT, cpLen, symOffset);   % no nullIdx: keep the empty bins
nVar_sc = mean(abs(rxFull(union(nullIdx, nFFT/2+1), :, :)).^2, "all");   % per RE, per Rx antenna
```

## Custom Pilot Patterns with ofdmPilotGrid (R2026a)

The default `ofdmPilotConfig` pattern suffices for most links. For a **custom** rectangular pilot layout — different spacing, specific symbols, or orthogonal FDM pilots across MIMO streams — build the locations with `ofdmPilotGrid` and assign them to the config. Do NOT hand-construct the 3-D `PilotLocations` array.

```matlab
pilotLocations = ofdmPilotGrid(scIndices, symIndices, clusterScPos, clusterSymPos);
```

- `scIndices`, `symIndices` — shape of one pilot cluster (1-based offsets within the cluster).
- `clusterScPos`, `clusterSymPos` — starting subcarrier/symbol positions; a cluster is placed at every combination.
- Absolute location = `clusterPos + offset - 1`. Subcarrier indices are **full-FFT-grid indices** (1..nFFT); guard-band indices are invalid, so valid values run 7..59 for a 64-FFT with `[6;5]` guard bands, with DC at `nFFT/2+1 = 33`. Avoid the DC index. Note this differs from the **active-grid** index space (1..nActiveSC, DC at 27 for these guards) used by `rxGrid` rows and `ofdmChannelEstimate`/`pilotSignal` outputs in the R2026a workflow above.
- Returns a 3-D array `[nPerCluster × 2 × nClusters]`: `(:,1,:)` = subcarrier index, `(:,2,:)` = symbol index.

For MIMO, give each stream its own group (`StreamGroups`) and its own grid so pilots are orthogonal (FDM) across streams. Use `validate` to check the configuration and `plot` to visualize it before transmitting.

```matlab
nFFT = 64; cpLen = 16; gb = [6;5]; nSym = 14;

% Custom FDM pilot grids: streams 1 and 2 on interleaved subcarriers
g1sc = setdiff(7:8:59, 33);   % stream-1 pilot subcarriers (skip DC=33)
g2sc = setdiff(11:8:59, 33);  % stream-2 pilot subcarriers
symPos = [1 5 9 13];          % pilot-bearing symbols
grid1 = ofdmPilotGrid(1, 1, g1sc, symPos);   % single-point clusters
grid2 = ofdmPilotGrid(1, 1, g2sc, symPos);

pc = ofdmPilotConfig(FFTLength=nFFT, NumGuardBandCarriers=gb, ...
    NumSymbols=nSym, NumTransmitStreams=2);
pc.StreamGroups   = {1, 2};              % each stream in its own group
pc.PilotLocations = {grid1, grid2};
n1 = size(grid1,3); n2 = size(grid2,3);
pc.PilotSymbols = {reshape(pskmod(randi([0 3],n1,1),4,pi/4), 1,1,n1), ...
                   reshape(pskmod(randi([0 3],n2,1),4,pi/4), 1,1,n2)};

validate(pc);   % errors if a stream is not in exactly one group, etc.
plot(pc);       % 3-D view of pilot locations per stream
```

Build the transmit grid and demodulate as in the R2026a workflow above (data on non-pilot positions, pilots inserted per stream, DC zeroed), then estimate:

```matlab
% rxGrid is 3-D: [nActiveSC x nSym x nRx]
hEst = ofdmChannelEstimate(rxGrid, pc, cpLen);   % hEst: [nActiveSC x nSym x nTx x nRx]
```

**Validated**: a 2×2 MIMO link with this custom grid estimates the channel and equalizes (MMSE with `nVar_sc`) to BER ≈ 0.010 at SNR_sc = 22 dB (perfect CSI: ≈ 0.003). See `ofdm-mimo.md` for the full MIMO estimate → equalize path.

## Pre-R2026a Pilot-Based Estimation (LS + Interpolation)

When `ofdmChannelEstimate` is not available, estimate the channel from received pilots using LS estimation and interpolate to **all active subcarrier positions** (not just data). This makes the estimate compatible with `ofdmEqualize`.

```matlab
% Extract received pilots
symOffset = cpLen;
[rxData, rxPilots] = ofdmdemod(rxSig, nFFT, cpLen, symOffset, nullIdx, pilotIdx);

% Known pilots
txPilots = pskmod(zeros(length(pilotIdx), nSym), 4, InputType="integer");

% LS estimate at pilot positions
H_pilots = rxPilots ./ txPilots;  % [nPilots x nSym]

% Interpolate to ALL active subcarrier positions (data + pilots)
activeIdx = setdiff((1:nFFT).', nullIdx);
pilotPos = find(ismember(activeIdx, pilotIdx));
allPos = (1:length(activeIdx)).';  % all active SC positions

H_all = zeros(length(activeIdx), nSym);
for sym = 1:nSym
    H_all(:, sym) = interp1(pilotPos, H_pilots(:, sym), allPos, 'linear', 'extrap');
end

% Equalize data subcarriers using ofdmEqualize
dataPos = find(~ismember(activeIdx, pilotIdx));
H_data = H_all(dataPos, :);
nVar_sc = nVar_td * nFFT;  % per-subcarrier noise variance
[eqData, ~] = ofdmEqualize(rxData, H_data(:), nVar_sc, Algorithm="mmse");
```

**Key points:** Interpolate on complex H values (not magnitude/phase separately). Always interpolate to all active positions first, then extract the data rows for `ofdmEqualize`.

Copyright 2026 The MathWorks, Inc.

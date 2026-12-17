# MIMO-OFDM

## Dimensional Contracts

| Object | Dimensions |
|--------|-----------|
| `ofdmmod` input (MIMO) | `[nDataSC × nSym × nStreams]` |
| `ofdmmod` output (MIMO) | `[nSamples × nStreams]` |
| `ofdmChannelResponse` output | `[nActiveSC × nSym × nTx × nRx]` |
| `ofdmChannelEstimate` output | `[nActiveSC × nSym × nTx × nRx]` |
| `ofdmEqualize` hEst (MIMO, no precoding) | `[(nActiveSC*nSym) × nTx × nRx]` |
| `ofdmEqualize` Heff (SVD precoded) | `[nActiveSC × nSts × nRx]` |
| `ofdmPrecode` input | `[nActiveSC × nSym × nSts]` |
| `ofdmPrecode` P | `[nSts × nTx × nActiveSC]` |
| `ofdmPrecode` output | `[nActiveSC × nSym × nTx]` |
| `blkdiagbfweights` chanmat{u} | `[nActiveSC × nTx × nRx_u]` |
| `blkdiagbfweights` wp output | `[nActiveSC × Nst × nTx]` |
| `blkdiagbfweights` wc{u} output | `[nActiveSC × nRx_u × ns_u]` (squeezed if ns_u=1) |
| `comm.MIMOChannel` input | `[nSamples × nTx]` |
| `comm.MIMOChannel` output | `[nSamples × nRx]` |

Number of spatial streams: `nSts ≤ nTx` and `nSts ≤ nRx`, i.e. `nSts ≤ min(nTx, nRx)`.

## comm.MIMOChannel Setup

`comm.MIMOChannel` requires `SpatialCorrelationSpecification='None'` to directly set antenna counts. Without this, antenna count is inferred from correlation matrices (default 2×2). For spatially correlated antennas, use `"Separate Tx Rx"` with nTx×nTx / nRx×nRx correlation matrices instead; the antenna counts then come from the matrix sizes.

```matlab
% nTx, nRx: antenna counts; pathDelays (s); avgPathGains (dB); fs: sample rate (Hz) = nFFT * subcarrier spacing; fd: max Doppler (Hz)
mimoChan = comm.MIMOChannel( ...
    SpatialCorrelationSpecification="None", ...
    NumTransmitAntennas=nTx, ...
    NumReceiveAntennas=nRx, ...
    PathDelays=pathDelays, ...
    AveragePathGains=avgPathGains, ...
    SampleRate=fs, ...
    MaximumDopplerShift=fd, ...
    PathGainsOutputPort=true, ...
    FadingTechnique="Sum of sinusoids");
```

Get path filters for `ofdmChannelResponse`:
```matlab
pathFilters = info(mimoChan).ChannelFilterCoefficients;
```

**Do NOT use `getPathFilters`** — this is not a method of `comm.MIMOChannel`/`comm.RayleighChannel`. The path filters are accessed only through `info(channel).ChannelFilterCoefficients`.

### Channel Sounding for Precoding (Reproducible Realization)

SVD precoding requires channel knowledge at the transmitter. To get the channel response for precoding AND then transmit through the same realization:

```matlab
% Configure channel with fixed seed for reproducibility
mimoChan = comm.MIMOChannel( ...
    ...  % (all parameters as above)
    FadingTechnique="Sum of sinusoids", ...
    RandomStream="mt19937ar with seed", ...
    Seed=42);

% Step 1: Sound channel (pass dummy signal to get path gains)
nSamplesPerFrame = (nFFT + cpLen) * nSym;
dummySig = complex(zeros(nSamplesPerFrame, nTx));
[~, pathGains] = mimoChan(dummySig);
pathFilters = info(mimoChan).ChannelFilterCoefficients;

% Step 2: Reset to reproduce same realization for actual transmission
reset(mimoChan);

% Step 3: Compute precoding weights from the channel response (as in Pattern B)
activeIdx = setdiff((1:nFFT).', nullIdx);
H = ofdmChannelResponse(pathGains, pathFilters, nFFT, cpLen, activeIdx);  % [nActiveSC × nSym × nTx × nRx]
[wp, ~] = blkdiagbfweights({squeeze(H(:, 1, :, :))}, nSts, nTx);
P = permute(wp, [2 3 1]);                          % [nSts × nTx × nActiveSC]

% Step 4: Precode, modulate, transmit through the same realization
txSig = ofdmmod(ofdmPrecode(dataGrid, P), nFFT, cpLen, nullIdx);   % dataGrid: [nActiveSC × nSym × nSts]
[rxSig, ~] = mimoChan(txSig);
```

**Requirements for `reset` to reproduce the same realization:**
- `FadingTechnique = "Sum of sinusoids"` (NOT `"Filtered Gaussian noise"`)
- `RandomStream = "mt19937ar with seed"` with a fixed `Seed`
- Do NOT call `release(mimoChan)` between sounding and transmission

Without these settings, `reset` does not guarantee the same fading realization.

## Pattern A: MIMO-OFDM with ZF/MMSE Equalization (No Precoding)

For spatial multiplexing without precoding, `nStreams = nTx` (one stream per antenna).

```matlab
% Transmit
data = randi([0 M-1], nDataSC, nSym, nTx);
modData = qammod(data, M, InputType="integer", UnitAveragePower=true);
txSig = ofdmmod(modData, nFFT, cpLen, nullIdx);  % [nSamples × nTx]

% Channel
[rxSig, pathGains] = mimoChan(txSig);             % [nSamples × nRx]
pathFilters = info(mimoChan).ChannelFilterCoefficients;

% Noise: per-Rx signal power equals the per-Tx sigPow because comm.MIMOChannel
% normalizes its outputs by 1/sqrt(nTx) (NormalizeChannelOutputs=true, the default).
% Do NOT add 10*log10(nTx); that is only correct with NormalizeChannelOutputs=false.
sigPow = 10*log10(nActiveSC / nFFT^2);
snr_wb = convertSNR(snr_sc, "snrsc", "snr", ...
    FFTLength=nFFT, NumActiveSubcarriers=nActiveSC);
[rxSigNoisy, nVar] = awgn(rxSig, snr_wb, sigPow);

% Perfect CSI
activeIdx = setdiff(1:nFFT, nullIdx);
H = ofdmChannelResponse(pathGains, pathFilters, nFFT, cpLen, activeIdx);
% H is [nActiveSC × nSym × nTx × nRx]

% Equalize — reshape H to [(nSC*nSym) × nTx × nRx]
hEst = reshape(H, [], nTx, nRx);
nVar_sc = nVar * nFFT;  % frequency-domain noise variance
symOffset = cpLen;
rxData = ofdmdemod(rxSigNoisy, nFFT, cpLen, symOffset, nullIdx);
eqData = ofdmEqualize(rxData, hEst, nVar_sc, Algorithm="zf");
% eqData is [nDataSC × nSym × nTx] — one equalized stream per Tx
```

For MMSE: replace `Algorithm="zf"` with `Algorithm="mmse"`. MMSE requires the noise variance argument.

**Shipping examples:** *OFDM Equalization for MIMO Channel* (`openExample('comm/OFDMEqualizationForMIMOChannelExample')`); *Apply OFDM to QPSK Signal Spatial Multiplexed Over Two Antennas* (`openExample('comm/ApplyOFDMToQPSKSignalSpatialMultiplexedOverTwoAntennasExample')`).

## Pattern B: SVD Precoding with ofdmPrecode

For precoding, `nSts ≤ min(nTx, nRx)` streams are mapped to `nTx` antennas via per-subcarrier SVD. Use `blkdiagbfweights` with a single-element cell for SU-MIMO precoding.

### Computing Precoding Weights and Effective Channel

```matlab
% H from ofdmChannelResponse: [nActiveSC × nSym × nTx × nRx]
H_batch = squeeze(H(:, 1, :, :));  % [nActiveSC × nTx × nRx] (quasi-static)

% Compute precoding weights (SU-MIMO = single-element cell)
[wp, ~] = blkdiagbfweights({H_batch}, [nSts], nTx);
% wp: [nActiveSC × nSts × nTx] — normalized, stream-selected
P = permute(wp, [2 3 1]);  % [nSts × nTx × nActiveSC] for ofdmPrecode

% Effective channel for ofdmEqualize (vectorized)
Heff = permute(pagemtimes(P, permute(H_batch, [2 3 1])), [3 1 2]);  % [nActiveSC × nSts × nRx]
% Equivalent loop:
%   for sc = 1:nActiveSC
%       Heff(sc,:,:) = P(:,:,sc) * squeeze(H_batch(sc,:,:));
%   end
```

`Heff` dimensions are `[nActiveSC × nSts × nRx]` matching `ofdmEqualize`'s `[nSC × NS × NR]` format. Pass it directly — no manual combining loop needed.

### Precoding and Transmission

```matlab
% Precode: [nSC × nSym × nSts] → [nSC × nSym × nTx]
precodedData = ofdmPrecode(modData, P);

% OFDM modulate: output is [nSamples × nTx]
txSig = ofdmmod(precodedData, nFFT, cpLen, nullIdx);
```

### Receiver Equalization

After demodulation, equalize using the effective channel directly:

```matlab
symOffset = cpLen;
rxData = ofdmdemod(rxSigNoisy, nFFT, cpLen, symOffset, nullIdx);
% rxData is [nActiveSC × nSym × nRx]

eqData = ofdmEqualize(rxData, Heff, nVar_sc, Algorithm="mmse");
% eqData is [nActiveSC × nSym × nSts]
```

No manual combining loop is needed — `ofdmEqualize` with `Heff` handles both combining and equalization in one step.

**Shipping examples:** *OFDM Precoding for a Static Frequency-Selective MIMO Channel* (`openExample('comm/OFDMPrecodingForAStaticFrequencySelectiveMIMOChannelExample')`); *OFDM Precoding Over a Static 2×2 MIMO Channel* (`openExample('comm/OFDMPrecodingOverAStatic2x2MIMOChannelExample')`).

## Pattern C: Pilot-Based MIMO Channel Estimation (R2026a)

Same R2026a workflow as in `ofdm-pilots-and-estimation.md` (guard-band-only `nullIdx`, DC zeroed in the grid, pilots placed directly in the grid), extended to `nTx` streams.

### Pilot Configuration

```matlab
pilotCfg = ofdmPilotConfig(nFFT, [nGuardLow; nGuardHigh], nSym, nTx);
validate(pilotCfg);
```

`StreamGroups` controls pilot orthogonality:
- `{[1 2]}` — streams 1 and 2 share subcarrier positions with orthogonal symbols (default)
- `{1, 2}` — streams use separate subcarrier positions (frequency-multiplexed pilots)

Default pilot symbols use Hadamard-like patterns (`[1,1; 1,-1]` scaled by QPSK) ensuring zero inner product across streams.

### Transmitter (R2026a Pilot Workflow)

```matlab
% Grid dimensions: nActiveSC = nFFT - sum(NumGuardBandCarriers) (includes DC position)
nGuardLow = 6; nGuardHigh = 5;
nullIdx = sort([1:nGuardLow, nFFT-nGuardHigh+1:nFFT]).';  % Guards only, NO DC
nActiveSC = nFFT - numel(nullIdx);                          % e.g., 53 for 64-FFT

% Build transmit grid [nActiveSC × nSym × nTx]
txGrid = complex(zeros(nActiveSC, nSym, nTx));

% Fill with data symbols (QAM/PSK)
txGrid(:) = qammod(randi([0 M-1], numel(txGrid), 1), M, ...
    InputType="integer", UnitAveragePower=true);

% Zero DC (it's now an active-grid position, not in nullIdx)
dcIdx = nFFT/2 + 1 - nGuardLow;  % DC position in active grid
txGrid(dcIdx, :, :) = 0;

% Insert pilots (overwrite data at pilot positions)
[pilotSym, pilotInd] = pilotSignal(pilotCfg);
txGrid(pilotInd) = pilotSym;

% Modulate (no pilotIdx argument — pilots are in the grid)
txSig = ofdmmod(txGrid, nFFT, cpLen, nullIdx);
```

### Receiver and Channel Estimation

```matlab
% Demodulate (no pilotIdx — get full active grid)
rxGrid = ofdmdemod(rxSig, nFFT, cpLen, symOffset, nullIdx);
% rxGrid is [nActiveSC × nSym × nRx]

% Estimate channel
hEst = ofdmChannelEstimate(rxGrid, pilotCfg, cpLen);
% hEst is [nActiveSC × nSym × nTx × nRx] — same 4D format as ofdmChannelResponse

% Equalize (nVar_sc = nVar * nFFT from awgn, as in Pattern A)
hEst_eq = reshape(hEst, [], nTx, nRx);
eqData = ofdmEqualize(rxGrid, hEst_eq, nVar_sc, Algorithm="mmse");
```

**Note:** pass `nVar_sc` (known, or measured on the empty bins), not `nVarEst`. See the note in `ofdm-pilots-and-estimation.md`.

**Shipping example:** *OFDM Modulation with Null and Pilot Packing* (`openExample('comm/OFDMModulationWithNullAndPilotPackingExample')`).

## Signal Power with Precoding

**The `pt` argument decides this, so always pass it explicitly.** `blkdiagbfweights(chanmat, ns, pt)`
normalizes the precoder to a *total* transmit power of `pt` across all `nTx` antennas, and `pt` defaults
to **1**, not to `nTx`:

| call | per-antenna power | total power | `sigPow` for `awgn` |
|---|---|---|---|
| `blkdiagbfweights(chanmat, ns, nTx)` | `nActiveSC / nFFT^2` | `nTx · nActiveSC / nFFT^2` | `10*log10(nActiveSC / nFFT^2)` |
| `blkdiagbfweights(chanmat, ns)` (`pt` = 1) | `nActiveSC / (nTx · nFFT^2)` | `nActiveSC / nFFT^2` | `10*log10(nActiveSC / (nTx · nFFT^2))` |

Measured per-antenna power / `(nActiveSC/nFFT^2)`: **1.0047** at `nTx`=4 and **1.0006** at `nTx`=8 with
`pt = nTx`; **0.2512** (≈1/4) and **0.1251** (≈1/8) with the default `pt` = 1.

Use `pt = nTx` so the per-antenna power matches the unprecoded case and `sigPow` stays the same formula
used everywhere else in this skill.

## Noise Variance in MIMO

- **Time-domain noise** is iid per Rx antenna with variance `σ²`
- **After `ofdmdemod`:** noise variance scales by `nFFT` → `nVar_sc = nVar * nFFT`
- **From `ofdmChannelEstimate`:** don't use `nVarEst`. It is a pilot-fit residual, far too low and scaled by nRx (see the note in `ofdm-pilots-and-estimation.md`).
- **For `ofdmEqualize` MMSE:** pass frequency-domain noise variance
- **Per-antenna power splitting is the `pt` = 1 case above**, not a competing convention: "fixed total
  power, per-antenna = total/nTx" describes the *default* `blkdiagbfweights` normalization, whereas the
  `nActiveSC/nFFT^2` formula in **Signal Power with Precoding** assumes `pt = nTx`. Pick one, pass `pt`
  explicitly, and derive `sigPow` from the row you picked. `awgn` then adds noise per Rx antenna
  independently.

## Pattern D: MU-MIMO Block-Diagonalization with blkdiagbfweights

`blkdiagbfweights` computes block-diagonalization precoding and combining weights for MU-MIMO in a single batched call. It nulls inter-user interference while preserving intra-user spatial multiplexing. Available in Communications Toolbox (R2020a and later, no Phased Array Toolbox needed).

### Interface

```matlab
[wp, wc] = blkdiagbfweights(chanmat, ns)
[wp, wc] = blkdiagbfweights(chanmat, ns, pt)
```

| Argument | Dimensions | Description |
|----------|-----------|-------------|
| `chanmat` | `{H1, H2, ...}` cell array | Per-user channel: each `[nActiveSC × nTx × nRx_u]` |
| `ns` | `[ns1, ns2, ...]` row vector | Streams per user |
| `pt` | scalar (default 1) | Total transmit power per subcarrier |
| `wp` (output) | `[nActiveSC × Nst × nTx]` | Precoding weights (`Nst = sum(ns)`) |
| `wc` (output) | cell `{[nSC × nRx_u × ns_u], ...}` | Per-user combining weights |

When `ns_u = 1`, `wc{u}` is squeezed to `[nActiveSC × nRx_u]`.

Power normalization: `||wp(sc,:,:)||_F^2 = pt` per subcarrier. Always use `pt = nTx` for correct per-antenna power.

### Full Workflow

```matlab
% Step 1: Get per-user channel from ofdmChannelResponse
% H_full is [nActiveSC × nSym × nTx × nRx] from each user's channel
H1 = squeeze(H1_full(:, 1, :, :));  % [nActiveSC × nTx × nRx] (quasi-static)
H2 = squeeze(H2_full(:, 1, :, :));
chanmat = {H1, H2};
ns = [1 1];  % 1 stream per user

% Step 2: Compute block-diag weights (pt=nTx for correct power)
[wp, wc] = blkdiagbfweights(chanmat, ns, nTx);

% Step 3: Permute for ofdmPrecode: [nActiveSC × Nst × nTx] → [Nst × nTx × nActiveSC]
W = permute(wp, [2 3 1]);

% Step 4: Precode and transmit
% txGrid: [nActiveSC × nSym × Nst] — one layer per stream across all users
txPrecoded = ofdmPrecode(txGrid, W);   % [nActiveSC × nSym × nTx]
txSig = ofdmmod(txPrecoded, nFFT, cpLen, nullIdx);

% Step 5: Channel + noise (each user has separate channel + AWGN)
[rxSig_u1, pathGains1] = mimoChan1(txSig);
[rxSigNoisy1, nVar] = awgn(rxSig_u1, snr_wb, sigPow);

% Step 6: Demodulate per user
rxGrid1 = ofdmdemod(rxSigNoisy1, nFFT, cpLen, cpLen, nullIdx);
% rxGrid1 is [nActiveSC × nSym × nRx]

% Step 7: Apply combining weights at receiver
% IMPORTANT: combining uses plain transpose (wc * y), NOT hermitian (conj(wc) * y)
% wc{u} is [nActiveSC × nRx] for ns=1
z1 = sum(reshape(wc{1}, nActiveSC, 1, nRx) .* rxGrid1, 3);  % [nActiveSC × nSym]

% Step 8: Compute effective scalar channel for equalization
% hEff(sc) = wc{u}(sc,:) * H_u(sc,:,:).' * W_u(sc,:).'  [real-valued, positive]
hEff1 = zeros(nActiveSC, 1);
for sc = 1:nActiveSC
    H_sc = squeeze(H1(sc,:,:));       % [nTx × nRx]
    W_sc = squeeze(wp(sc, 1, :));     % [nTx × 1] — stream 1 = user 1 (when ns=[1,1])
    % General: user u's streams are indices sum(ns(1:u-1)) + (1:ns(u))
    % H_sc.' gives [nRx × nTx] for receive combining (ofdmChannelResponse uses row-input convention)
    hEff1(sc) = wc{1}(sc,:) * H_sc.' * W_sc;
end

% Step 9: Equalize (scalar division — hEff is real-positive)
eqData1 = z1 ./ hEff1;
```

**Key properties:**
- Combining uses **transpose** (`wc * y`), not hermitian transpose
- Effective channel gain `hEff` is **real and positive** per subcarrier
- Inter-user interference is numerically zero after block-diagonalization
- With `pt = nTx`: signal power = `10*log10(nActiveSC / nFFT^2)` (same as Pattern B)

**Quasi-static validity:** This pattern uses the symbol-1 channel for the whole frame, valid only when `fd · T_frame ≪ 1`. If the frame is long enough that this doesn't hold, run inside a Monte-Carlo loop over short frames (reset channel each frame, average BER across N frames) rather than precoding with a stale channel across a long frame.

### When ns > 1 (Multiple Streams per User)

When a user has multiple streams, `wc{u}` is `[nActiveSC × nRx_u × ns_u]`:

```matlab
ns = [2 1];  % user 1 gets 2 streams, user 2 gets 1
[wp, wc] = blkdiagbfweights(chanmat, ns, nTx);
% wc{1}: [nActiveSC × nRx × 2] — apply each combining vector separately
% wc{2}: [nActiveSC × nRx]     — single combining vector (squeezed)
```

**Shipping example:** *Spatial Multiplexing with Block Diagonal Weights* (`openExample('phased_comm/SpatialMultiplexingWithBlockDiagonalWeightsExample')`).

## MU-MIMO Precoding (Manual ZF)

For simple single-antenna users where `blkdiagbfweights` is not needed:

```matlab
% H_all: combined channel [nRx_total × nTx] for all users at SC k
% Each user has nRxPerUser receive antennas
% H_all = [H_user1; H_user2; ...] where H_user_i is [nRxPerUser × nTx]

% ZF precoder: pseudo-inverse of combined channel
W_zf = H_all' / (H_all * H_all');  % [nTx × nRx_total]

% Normalize columns for equal power per user
for u = 1:nUsers
    cols = (u-1)*nRxPerUser + (1:nRxPerUser);
    W_zf(:, cols) = W_zf(:, cols) / norm(W_zf(:, cols), 'fro') * sqrt(nTx/nUsers);
end
```

## Common Mistakes

| Mistake | Why It's Wrong | Correct Approach |
|---------|---------------|-----------------|
| `getPathFilters(channel)` | Not a method of `comm.MIMOChannel`/`comm.RayleighChannel` | `info(channel).ChannelFilterCoefficients` |
| Same pilot on all Tx antennas | Cannot separate per-Tx channels | Orthogonal pilots (Hadamard/DFT or `ofdmPilotConfig`) |
| Single wideband P for all SCs | Wrong in frequency-selective channels | `blkdiagbfweights` computes per-SC automatically |
| `nStreams = nTx` always | Streams limited by Rx too | `nSts ≤ min(nTx, nRx)` |
| Pass 4D H directly to `ofdmEqualize` | Wrong dimensions — errors or silent misinterpretation | `reshape(H, [], nTx, nRx)` |
| Leave `SpatialCorrelationSpecification` at its default and set `NumTransmitAntennas` | The default is `"Separate Tx Rx"` with 2×2 identity matrices, so the counts come from the matrix sizes and `NumTransmitAntennas` is ignored | Uncorrelated: `"None"` + `NumTransmitAntennas`/`NumReceiveAntennas`. Correlated: `"Separate Tx Rx"` with `TransmitCorrelationMatrix` (nTx×nTx) and `ReceiveCorrelationMatrix` (nRx×nRx) |
| Use `'measured'` power in `awgn` for MIMO | Fading + precoding changes power unpredictably | Use explicit `sigPow = 10*log10(nActiveSC/nFFT^2)` |
| Pass `nVarEst` from `ofdmChannelEstimate` to `ofdmEqualize` | Pilot-fit residual: far below the true noise and ×nRx, so MMSE ≈ ZF | `nVar_sc = nVar * nFFT` from `awgn`, or empty-bin power |
| Manual SVD loop + Frobenius normalization | Error-prone, verbose, extra dependencies | `blkdiagbfweights({H}, [nSts], nTx)` — normalized, stream-selected, Comm Toolbox only |
| `blkdiagbfweights` combining with `conj(wc)` or `wc'` | Wrong conjugation — gains become complex | Use `wc{u}(sc,:) * y` (plain transpose product) |
| `blkdiagbfweights` with `pt=1` then manual Frobenius norm | Double normalization — incorrect power | Use `pt=nTx` (built-in norm), skip manual normalization |
| Omitting `pt`, then using `sigPow = 10*log10(nActiveSC/nFFT^2)` | `pt` defaults to **1**, so per-antenna power is `nTx`× lower — `sigPow` overstates it by `10*log10(nTx)` (6 dB at 4 Tx, 9 dB at 8 Tx) and `awgn` under-noises the link | Pass `pt = nTx` explicitly, or derive `sigPow` from the `pt`=1 row in **Signal Power with Precoding** |
| Adding `10*log10(nTx)` to `sigPow` after `comm.MIMOChannel` | The default `NormalizeChannelOutputs=true` already scales the outputs by 1/sqrt(nTx), so the per-Rx power equals `sigPow` and the noise comes out nTx× too high (6 dB at 4 Tx) | Keep `sigPow = 10*log10(nActiveSC/nFFT^2)`; add `10*log10(nTx)` only when `NormalizeChannelOutputs=false` |
| Per-antenna power = total/nStreams | Wrong when nTx > nStreams | Per-antenna power = total/nTx |

Copyright 2026 The MathWorks, Inc.

# OFDM System Design — SNR, Parameters, and Configurations

## SNR and Noise for OFDM

For general `convertSNR` and `awgn` patterns, see `matlab-add-awgn`.

### Signal Power

OFDM time-domain signal power with unit-power modulation symbols:

```
sigPow = nActiveSC / nFFT^2    (linear)
sigPow_dBW = 10*log10(nActiveSC) - 20*log10(nFFT)    (dB)
```

This is due to MATLAB's `ifft` using 1/N normalization. `nActiveSC` includes both data and pilot subcarriers.

For MIMO (per-antenna power, precoded links), see `ofdm-mimo.md`.

### Converting Between SNR Domains

| From | To | Formula |
|------|----|---------|
| SNR_sc | SNR_wb | `convertSNR(snr_sc, "snrsc", "snr", FFTLength=nFFT, NumActiveSubcarriers=nActiveSC)` |
| SNR_wb | SNR_sc | `convertSNR(snr_wb, "snr", "snrsc", FFTLength=nFFT, NumActiveSubcarriers=nActiveSC)` |
| SNR_sc | Eb/No | `convertSNR(snr_sc, "snr", "ebno", BitsPerSymbol=bps)` |
| SNR_sc | Eb/No (coded) | `convertSNR(snr_sc, "snr", "ebno", BitsPerSymbol=bps, CodingRate=R)` |
| Eb/No | SNR_sc | `convertSNR(ebno, "ebno", "snr", BitsPerSymbol=bps, CodingRate=R)` |

**Note:** `convertSNR` does NOT handle CP overhead. CP samples carry the same signal power as OFDM symbol samples, so the overhead is accounted for by using explicit signal power in `awgn`.

### Complete Noise Addition Recipe

```matlab
% 1. Signal power (deterministic from OFDM parameters)
nActiveSC = nFFT - length(nullIdx);
sigPow = 10*log10(nActiveSC / nFFT^2);

% 2. Convert per-subcarrier SNR to wideband SNR
snr_wb = convertSNR(snr_sc, "snrsc", "snr", ...
    FFTLength=nFFT, NumActiveSubcarriers=nActiveSC);

% 3. Add noise with explicit power
[rxSig, nVar] = awgn(txSig, snr_wb, sigPow);

% 4. After ofdmdemod: frequency-domain noise variance
nVar_sc = nVar * nFFT;
```

### Converting to Eb/No (for `berawgn` comparison)

`berawgn` requires Eb/No — do NOT pass SNR_sc directly. Always convert SNR_sc to Eb/No first using `convertSNR`, then call `berawgn`. The same applies if using `erfc` or `qfunc` closed-form expressions: the argument must be derived from Eb/No, not SNR_sc.

```matlab
% Per-subcarrier SNR -> Eb/No (uncoded)
ebno = convertSNR(snr_sc, "snr", "ebno", BitsPerSymbol=log2(M));
ber_theory = berawgn(ebno, 'psk', M, 'nondiff');

% Per-subcarrier SNR -> Eb/No (coded, e.g., rate-1/2 LDPC)
ebno_coded = convertSNR(snr_sc, "snr", "ebno", ...
    BitsPerSymbol=log2(M), CodingRate=0.5);
```

### Noise Variance for Soft Demodulation

```matlab
% Capture noise variance from awgn
[rxSig, nVar] = awgn(txSig, snr_wb, sigPow);

% After ofdmdemod (FFT sums nFFT terms), noise variance scales by nFFT
nVar_sc = nVar * nFFT;

% Pass to soft demodulator
llr = qamdemod(rxData, M, UnitAveragePower=true, ...
    OutputType="approxllr", NoiseVariance=nVar_sc);
```

## Variable CP Length

`ofdmmod`/`ofdmdemod` support per-symbol CP length via a row vector:

```matlab
% 7 symbols: first has longer CP (like LTE slot structure)
cpLens = [20, 16, 16, 16, 16, 16, 16];  % row vector, length = nSym
nSym = length(cpLens);
data = complex(randn(nDataSC, nSym), randn(nDataSC, nSym));

txSig = ofdmmod(data, nFFT, cpLens, nullIdx);
symOffset = cpLens;  % default: skip entire CP
rxData = ofdmdemod(txSig, nFFT, cpLens, symOffset, nullIdx);
```

## Parameter Derivation from Physical Specifications

Given physical channel characteristics, derive OFDM parameters systematically:

### Inputs

| Physical spec | Symbol | Determines |
|---------------|--------|-----------|
| Bandwidth | BW | Sample rate, nFFT |
| Subcarrier spacing | ΔF | nFFT = ceil(BW/ΔF), rounded to power of 2 |
| RMS delay spread | τ_rms | CP length, pilot spacing |
| Maximum Doppler shift | f_D | Maximum symbol duration, time-domain pilot density |

### Step 1: FFT Size and Sample Rate

```matlab
deltaF = 15e3;                            % subcarrier spacing (Hz)
BW = 10e6;                                % system bandwidth (Hz)
nFFT_min = ceil(BW / deltaF);            % minimum FFT size
nFFT = 2^nextpow2(nFFT_min);             % round up to power of 2
Fs = nFFT * deltaF;                       % sample rate (Hz)
```

### Step 2: CP Length from Delay Spread

CP must exceed the maximum channel delay to prevent ISI:

```matlab
tau_rms = 5e-6;                           % RMS delay spread (s)
tau_max = 10 * tau_rms;                   % rule of thumb: max delay ≈ 10× RMS
cpLen = ceil(tau_max * Fs);               % CP in samples (must exceed tau_max)
% Verify: cpLen/Fs > tau_max
```

**Rule of thumb:** `cpLen ≈ ceil(10 * tau_rms * Fs)`. Use measured or specified max delay when available.

### Step 3: Guard Subcarriers

```matlab
nUsableSC = floor(BW / deltaF);          % subcarriers within usable BW
nGuardTotal = nFFT - nUsableSC;           % total guard subcarriers
nGuardLow = ceil(nGuardTotal / 2);        % lower guard band
nGuardHigh = nGuardTotal - nGuardLow;     % upper guard band
nullIdx = [1:nGuardLow, nFFT/2+1, nFFT-nGuardHigh+1:nFFT].';  % +DC
nActiveSC = nFFT - length(nullIdx);
```

### Step 4: Pilot Spacing from Coherence Bandwidth

Pilots must sample the channel at least at the Nyquist rate in frequency. The coherence bandwidth determines the maximum spacing:

```matlab
Bc = 1 / (5 * tau_rms);                  % coherence bandwidth (Hz)
maxPilotSpacingSC = floor(Bc / deltaF);   % max spacing in subcarriers
assert(maxPilotSpacingSC >= 2, ...
    'Coherence bandwidth < 2 subcarriers: every subcarrier would be a pilot. Reduce deltaF.');

% Minimum number of pilots
nPilotsMin = ceil(nActiveSC / maxPilotSpacingSC);

% Place pilots uniformly across active subcarriers
activeIdx = setdiff((1:nFFT).', nullIdx);
pilotStep = maxPilotSpacingSC;            % gives nPilotsMin pilots
pilotIdx = activeIdx(1:pilotStep:nActiveSC);

% Verify no overlap with null indices
assert(isempty(intersect(pilotIdx, nullIdx)), ...
    'Pilot indices must not overlap null/guard indices');
```

**Design constraint:** If `maxPilotSpacingSC < 2`, the channel varies too rapidly for the given subcarrier spacing — consider reducing ΔF (larger nFFT) or accepting degraded estimation.

### Step 5: Symbol Duration and Doppler Constraint

The OFDM symbol duration must be short relative to the channel coherence time:

```matlab
f_D = 50;                                 % max Doppler shift (Hz)
T_coherence = 1 / (4 * f_D);             % coherence time (s)
T_sym = (nFFT + cpLen) / Fs;              % OFDM symbol duration (s)
% Verify: T_sym << T_coherence (typically T_sym < T_coherence/10)
assert(T_sym < T_coherence, ...
    'Symbol too long for Doppler — reduce nFFT or increase Fs');
```

### Complete Example

```matlab
% Physical specs
BW = 10e6; deltaF = 15e3; tau_rms = 5e-6; f_D = 50;

% Derive parameters
nFFT = 2^nextpow2(ceil(BW / deltaF));    % 1024
Fs = nFFT * deltaF;                       % 15.36 MHz
cpLen = ceil(10 * tau_rms * Fs);          % 768 samples
nUsableSC = floor(BW / deltaF);           % 666
nGuardTotal = nFFT - nUsableSC;           % 358
nGuardLow = ceil(nGuardTotal / 2);        % 179
nGuardHigh = nGuardTotal - nGuardLow;     % 179
nullIdx = [1:nGuardLow, nFFT/2+1, nFFT-nGuardHigh+1:nFFT].';
nActiveSC = nFFT - length(nullIdx);       % 665

% Pilot density
Bc = 1 / (5 * tau_rms);                  % 40 kHz
maxPilotSpacingSC = floor(Bc / deltaF);   % 2 subcarriers
assert(maxPilotSpacingSC >= 2, ...
    'Coherence bandwidth < 2 subcarriers: every subcarrier would be a pilot. Reduce deltaF.');
nPilotsMin = ceil(nActiveSC / maxPilotSpacingSC);  % 333
activeIdx = setdiff((1:nFFT).', nullIdx);
pilotStep = maxPilotSpacingSC;            % gives nPilotsMin pilots
pilotIdx = activeIdx(1:pilotStep:nActiveSC);

% Doppler check
T_sym = (nFFT + cpLen) / Fs;              % 116.7 μs
T_coherence = 1 / (4 * f_D);             % 5 ms — OK (T_sym << T_coh)

% Overhead
cpOverhead = cpLen / (nFFT + cpLen);      % 42.9%
guardOverhead = 1 - nActiveSC/nFFT;       % 35.1%
pilotOverhead = length(pilotIdx) / nActiveSC;  % 50.1%
fprintf('Total data efficiency: %.1f%%\n', ...
    100 * (1-cpOverhead) * (1-guardOverhead) * (1-pilotOverhead));  % 18.5%
```

## Common OFDM Configurations

| Config | nFFT | CP | SCS | BW | Active SCs | Nulls |
|--------|------|----|-----|-----|-----------|-------|
| WiFi-like (20 MHz) | 64 | 16 | 312.5 kHz | 20 MHz | 52 | 12 |
| LTE-like (10 MHz) | 1024 | 72 | 15 kHz | 10 MHz | 600 | 424 |
| 5G-like (100 MHz) | 4096 | 288 | 30 kHz | 100 MHz | 3276 | 820 |

### WiFi-like (64-FFT) Subcarrier Allocation

```matlab
nFFT = 64; cpLen = 16;
nullIdx = [1:6, 33, 60:64].';       % 12 nulls: 6 lower + DC + 5 upper
pilotIdx = [12; 26; 40; 54];         % 4 pilots
nDataSC = 48;                         % 52 active - 4 pilots
```

## `ofdmmod` vs `comm.OFDMModulator` — When to Use Which

`ofdmmod` is the default for this skill. Use `comm.OFDMModulator` **only** when windowing is required (transmitter side only — always use `ofdmdemod` function for demodulation).

| Feature | `ofdmmod` function | `comm.OFDMModulator` SO |
|---------|-------------------|------------------------|
| Raised cosine windowing | No | **Yes** (`Windowing`, `WindowLength`) |
| Arbitrary null subcarrier indices | **Yes** (any index vector) | No (contiguous guard bands + DC only) |
| Per-symbol varying pilot locations | No (fixed across symbols) | **Yes** |
| Variable CP per symbol | Yes (vector, R2024a and later) | Yes |
| MIMO / multi-stream | Yes (3rd dim) | Yes (`NumTransmitAntennas`) |
| Oversampling | Yes | Yes |
| dlarray / deep learning | **Yes** | No |
| GPU arrays | **Yes** | No |
| C/C++ code generation | **Yes** (R2025a and later) | Yes |
| Batch dimension (4-D input) | **Yes** | No |
| `symOffset` (demod side) | **Yes** (`ofdmdemod`) | No (`comm.OFDMDemodulator` has no equivalent) |
| Resource mapping visualization | No | **Yes** (`showResourceMapping`) |

**Important:** Do NOT use `comm.OFDMDemodulator` — it lacks `symOffset` control and offers no advantage over `ofdmdemod`. If you use `comm.OFDMModulator` for TX windowing, pair it with `ofdmdemod` (function) for RX.

```matlab
% Example: TX with windowing, RX with ofdmdemod function
ofdmMod = comm.OFDMModulator( ...
    FFTLength=nFFT, ...
    CyclicPrefixLength=cpLen, ...
    NumGuardBandCarriers=[nGuardLow; nGuardHigh], ...
    InsertDCNull=true, ...
    Windowing=true, ...
    WindowLength=cpLen/2);

txSig = ofdmMod(dataGrid);
% ... channel + noise ...
symOffset = cpLen;
rxData = ofdmdemod(rxSig, nFFT, cpLen, symOffset, nullIdx);
```

Copyright 2026 The MathWorks, Inc.

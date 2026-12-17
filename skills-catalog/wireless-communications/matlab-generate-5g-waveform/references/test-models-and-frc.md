# Terrestrial Test Models and Fixed Reference Channels

## Basic Usage

```matlab
wavegen = hNRReferenceWaveformGenerator(RC, BW, SCS, DM, NCELLID);
[waveform, waveinfo] = generateWaveform(wavegen);
```

| Argument | Description | Default |
|----------|-------------|---------|
| `RC` | Reference channel identifier (see tables below) | Required |
| `BW` | Channel bandwidth: `'10MHz'`, `10`, or `"10MHz"` | Test models and DL FRCs: 10 MHz (FR1), 100 MHz (FR2). UL FRCs: their own TS 38.104 Annex A value (FR1 5 to 100 MHz, FR2 50 to 200 MHz) |
| `SCS` | Subcarrier spacing: `'15kHz'`, `15`, or `"15kHz"` | Test models and DL FRCs: 15 kHz (FR1), 120 kHz (FR2). UL FRCs: their own Annex A value |
| `DM` | Duplex mode: `'FDD'` or `'TDD'` | FDD (FR1), TDD (FR2) |
| `NCELLID` | Physical cell ID | 1 (DL), 0 (UL) |

The BW and SCS combination must be valid per
`hNRReferenceWaveformGenerator.FR1BandwidthTable` (`FR2BandwidthTable` for FR2).
The valid set depends on the release.

For a test model or DL FRC, `RC`, `BW` and `SCS` are the arguments you normally
supply. A UL FRC (`G-FR1-...`, `G-FR2-...`) already has the bandwidth and SCS of
its Annex A definition, so pass `BW` and `SCS` only when the task asks for
other values. `DM` and `NCELLID` are optional — pass them only when the task
specifies a particular duplex mode or cell ID. Restating their defaults (`'FDD'`,
and `1` for DL or `0` for UL) adds nothing:

```matlab
% Requested: model, bandwidth, SCS only
wavegen = hNRReferenceWaveformGenerator('NR-FR1-TM1.1', '10MHz', '15kHz');
```

## Valid FR1 Test Models

The helper lists the identifiers of the installed release. The table says what
each one is for:

```matlab
hNRReferenceWaveformGenerator.FR1TestModels
```

| Identifier | Description |
|-----------|-------------|
| `'NR-FR1-TM1.1'` | Full-band QPSK (output power, emissions, ACLR) |
| `'NR-FR1-TM1.2'` | Full-band QPSK with boosted and deboosted PRBs (ACLR, emissions) |
| `'NR-FR1-TM2'` | 64QAM on 1 PRB per PDSCH (power dynamics, 64QAM EVM at low power) |
| `'NR-FR1-TM2a'` | 256QAM on 1 PRB per PDSCH |
| `'NR-FR1-TM2b'` | 1024QAM on 1 PRB per PDSCH |
| `'NR-FR1-TM3.1'` | Full-band 64QAM (64QAM EVM) |
| `'NR-FR1-TM3.1a'` | Full-band 256QAM (256QAM EVM) |
| `'NR-FR1-TM3.1b'` | Full-band 1024QAM (1024QAM EVM) |
| `'NR-FR1-TM3.2'` | Full band, 16QAM on part of the PRBs and QPSK on the rest (16QAM EVM) |
| `'NR-FR1-TM3.3'` | Full-band QPSK with boosted and deboosted PRBs (QPSK EVM) |

## Valid FR2 Test Models

```matlab
hNRReferenceWaveformGenerator.FR2TestModels
```

| Identifier | Description |
|-----------|-------------|
| `'NR-FR2-TM1.1'` | Full-band QPSK |
| `'NR-FR2-TM2'` | 64QAM on 1 PRB per PDSCH |
| `'NR-FR2-TM2a'` | 256QAM on 1 PRB per PDSCH |
| `'NR-FR2-TM3.1'` | Full-band 64QAM |
| `'NR-FR2-TM3.1a'` | Full-band 256QAM |

## Valid DL Fixed Reference Channels

These lists, like the test-model and UL FRC lists, work once the helper folder
is on the path (after `copyExampleHelpers`). The names have the form
`'DL-FRC-FR1-<modulation>'`, for example `'DL-FRC-FR1-64QAM'`:

```matlab
hNRReferenceWaveformGenerator.FR1DownlinkFRC
hNRReferenceWaveformGenerator.FR2DownlinkFRC
```

## Valid UL Fixed Reference Channels

**FR1:** `'G-FR1-Ax-y'` format, where x = 1-5 and y varies. Examples:
`'G-FR1-A1-1'` through `'G-FR1-A5-14'`. Full list available via:

```matlab
hNRReferenceWaveformGenerator.FR1UplinkFRC
```

**FR2:** `'G-FR2-Ax-y'` format. Full list:

```matlab
hNRReferenceWaveformGenerator.FR2UplinkFRC
```

## Visualizing the Resource Grid

```matlab
displayResourceGrid(wavegen);
```

## Modifying Test Model Parameters

The `Config` property is read-only by default. To customize:

```matlab
wavegen = makeConfigWritable(wavegen);

% Example: enable transport coding on all PDSCHs
pdschArray = [wavegen.Config.PDSCH{:}];
[pdschArray.Coding] = deal(true);
wavegen.Config.PDSCH = num2cell(pdschArray);

[waveform, waveinfo] = generateWaveform(wavegen);
```

The `Config` property is an `nrDLCarrierConfig` or `nrULCarrierConfig` object,
so all the same customization patterns apply.

## Output Structure

```matlab
[waveform, waveinfo, info] = generateWaveform(wavegen);   % or generateWaveform(wavegen, numSubframes)
```

| Output and field | Contents |
|------------------|----------|
| `waveinfo.ResourceGridBWP` | Resource grid (subcarriers x symbols) |
| `waveinfo.Info.SampleRate` | Waveform sample rate |
| `waveinfo.Info.Nfft` | FFT size |
| `info.ResourceGrids`, `info.WaveformResources` | The same fields as the `info` output of `nrWaveformGenerator` |
| `info.ResourceGridSSBurst` | The SS burst grid (R2026a+). DL FRCs have the SS burst enabled. For TMs (SS burst off) it is empty, and UL FRCs do not have it, so check `isfield` and `~isempty` before plotting |

For the plotting convention in SKILL.md (`info.ResourceGrids(k)` and the SS burst
grid), take the **third** output. The default length is 10 ms for FDD and 20 ms
for TDD. Pass `numSubframes` only when the task asks for another length.

## Common Mistakes

- **Wrong model name format:** Use `'NR-FR1-TM1.1'` not `'FR1-TM1.1'` or
  `'TM1.1'`. The `NR-` prefix is required.
- **Function does not exist:** If `hNRReferenceWaveformGenerator` is not found,
  `copyExampleHelpers` was not run on the script, or the script's first line
  does not put `helpers/<example>/` on the path.
- **Hallucinated alternatives:** `nrTMWaveformGenerator`, `h5gNRTMConfig`,
  `nrTestModel`, `nrRMCDL` do **not exist**. Only
  `hNRReferenceWaveformGenerator` is available.

----

Copyright 2026 The MathWorks, Inc.

----

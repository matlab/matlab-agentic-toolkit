# API Reference

For a property, value, or object not listed here, run `help <objectName>`; for
web pages, see [documentation-links.md](documentation-links.md).

## Key Functions

| Function / Class | Purpose |
|-----------------|---------|
| `nrWaveformGenerator` | Generate time-domain waveform from carrier config |
| `nrDLCarrierConfig` | DL carrier config (wraps all DL channels) |
| `nrULCarrierConfig` | UL carrier config (wraps all UL channels) |
| `nrSCSCarrierConfig` | SCS carrier: `SubcarrierSpacing`, `NSizeGrid`, `NStartGrid` |
| `nrWavegenBWPConfig` | BWP: `SubcarrierSpacing`, `NSizeBWP`, `NStartBWP` |
| `nrWavegenPDSCHConfig` | PDSCH: `Modulation`, `Power`, `DMRSPower`, `PRBSet` |
| `nrWavegenPUSCHConfig` | PUSCH: `Modulation`, `Power`, `DMRSPower` |
| `nrWavegenPUCCH0Config` .. `nrWavegenPUCCH4Config` | PUCCH formats 0–4 |
| `nrWavegenSRSConfig` | SRS config |
| `nrWavegenPDCCHConfig` | PDCCH config (links via `SearchSpaceID`) |
| `nrCORESETConfig` | CORESET: `FrequencyResources`, `Duration` |
| `nrSearchSpaceConfig` | Links PDCCH to CORESET via IDs |
| `nrWavegenSSBurstConfig` | SS burst: `BlockPattern`, `TransmittedBlocks` |
| `nrWavegenCSIRSConfig` | CSI-RS config |
| `hNRReferenceWaveformGenerator` | Standard TMs and FRCs (example helper) |
| `validateConfig` | Check structural rules (method on carrier config) |
| `openInGenerator` | Open config in 5G Waveform Generator app |

**DM-RS power note:** `Power` and `DMRSPower` (dB) are optional. `DMRSPower` is
the DM-RS power relative to the data REs. Its default is 0, so there is no boost.
On R2026b+, `DMRSPower = []` applies the boost of TS 38.214 Table 4.1-1 (PDSCH)
or Table 6.2.2-1 (PUSCH): 0, 3 or 4.77 dB for 1, 2 or 3 CDM groups without data.
Before R2026b, `[]` errors. Set it only when the task asks for the boost.

## Do Not Mix API Levels

These primitive objects are incompatible with `nrWaveformGenerator`:

| Use with `nrWaveformGenerator` | Do not use with `nrWaveformGenerator` |
|-------------------------------|--------------------------------------|
| `nrDLCarrierConfig` / `nrULCarrierConfig` | `nrCarrierConfig` |
| `nrWavegenPDSCHConfig` | `nrPDSCHConfig` |
| `nrWavegenPUSCHConfig` | `nrPUSCHConfig` |

Do not use primitive-level functions (`nrCarrierConfig` + `nrPDSCH` +
`nrOFDMModulate`) for waveform generation — those are for individual channel
signal processing, not waveform construction. `nrWaveformGenerator` handles
channel multiplexing, power scaling, and OFDM modulation correctly.

## Output Structure

`[waveform, info] = nrWaveformGenerator(cfg)` returns:

| Field | Contents |
|-------|----------|
| `waveform` | Complex time-domain samples (N x P, P = antennas) |
| `info.ResourceGrids(k).ResourceGridBWP` | Grid sized to BWP (NSizeBWP*12 subcarriers) |
| `info.ResourceGrids(k).ResourceGridInCarrier` | Grid sized to full carrier |
| `info.ResourceGridSSBurst.ResourceGrid` | SSB grid (DL only, R2026a+). Before R2026a there is no SS burst grid in `info` |

**There is no field called `ResourceGrid` in `info.ResourceGrids`.** Use
`ResourceGridBWP` or `ResourceGridInCarrier`.

For the other fields, such as `info.ResourceGrids(k).Info.SampleRate` and
`info.WaveformResources`, see the `nrWaveformGenerator` reference page
(`ref/nrwaveformgenerator.html` in [documentation-links.md](documentation-links.md)).

For `hNRReferenceWaveformGenerator`, `[waveform, waveinfo, info] = generateWaveform(wavegen)`
returns the grid in `waveinfo.ResourceGridBWP` and the rate in `waveinfo.Info.SampleRate`.
The third output `info` has `ResourceGrids` and, from R2026a, `ResourceGridSSBurst`
(empty for TMs, absent for UL FRCs).

----

Copyright 2026 The MathWorks, Inc.

----

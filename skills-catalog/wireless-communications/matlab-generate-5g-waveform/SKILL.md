---
name: matlab-generate-5g-waveform
description: >
  Generate 3GPP-compliant 5G NR downlink and uplink baseband waveforms.
  Use to create NR signals, test model (TM) waveforms, fixed reference
  channels (FRC), NTN test models and RMC/FRC presets (NR over satellite),
  NR sidelink PSSCH waveforms, downlink carrier-aggregated waveforms, SIB1
  initial-access waveforms, PRACH,
  or test vectors for conformance testing. Covers PDSCH, PUSCH, PDCCH, PUCCH,
  SRS, SSBurst, CSI-RS, DM-RS, PT-RS, CORESET and BWP parameters including
  bandwidth, SCS, modulation, numerology, FR1, FR2, TDD, FDD and multi-BWP
  setups. Use for signal generation, RF instrument playback, or IQ baseband
  synthesis. Not for EVM or ACLR measurement or GNSS signals. For 6G and
  ISAC, use matlab-simulate-6g-system. Requires 5G Toolbox.
license: https://www.mathworks.com/content/dam/mathworks/license/pmrl/license.md
metadata:
  author: MathWorks
  version: "1.4"
---

# Generate 5G NR Waveforms

Generate standard-compliant 5G NR downlink and uplink waveforms with
`nrWaveformGenerator`.

## When to Use

- Generate a 5G NR waveform (DL: PDSCH, PDCCH, SSBurst, CSI-RS; UL: PUSCH, PUCCH, SRS)
- Generate NR test model (TM) or fixed reference channel (FRC) waveforms
- Configure bandwidth, SCS, modulation, power, or multi-bandwidth-part layouts
- Generate NTN (NR over satellite) test models and RMC/FRC presets, NR sidelink
  PSSCH waveforms, downlink carrier-aggregated waveforms, SIB1 initial-access
  waveforms, or PRACH

## When Not to Use

- Channel modeling or propagation — use `nrTDLChannel` or `nrCDLChannel` (an
  `NTN-*` delay profile only for an NTN link)
- Receiver processing or decoding — use `nrPDSCHDecode`, `nrDLSCHDecoder`
- End-to-end link-level simulation (BLER, throughput) — build the chain from
  `nrDLSCH`, `nrPDSCH`, a channel model, and `nrDLSCHDecoder`
- Custom or non-standard OFDM (own FFT size, cyclic prefix, pilots) — use `matlab-design-ofdm-system`
- Over-the-air transmit or IQ capture on an NI USRP — generate here, then use `matlab-transmit-capture-usrp`
- Adding noise at a target SNR — use `matlab-add-awgn`
- 6G / pre-6G waveforms (`pre6G*`) and 5G or 6G ISAC (sensing with a 5G waveform, TR 38.901 ISAC channel) — use `matlab-simulate-6g-system`
- Measuring EVM, ACLR, CCDF/PAPR, in-band emissions or spectral flatness — out of scope. Generate here, then measure separately
- GNSS navigation signals (GPS, Galileo, NavIC) — use `matlab-generate-gnss-waveform`
- System-level 5G network simulation with `nrGNB`/`nrUE` nodes (scheduling, throughput, network-level CA or sidelink) — use `matlab-simulate-wireless-network`
- Spectral measurements beyond a quick `pspectrum` look (occupied bandwidth, band power) — use `matlab-analyze-spectrum`
- RF front-end or PA modeling — generate here, then use `matlab-model-rf`
- Triggered capture on a 5G NR PSS/SSS — use `matlab-detect-capture-usrp`
- LTE sidelink — use LTE Toolbox directly

## API Choice

| Need | API |
|------|-----|
| Custom DL waveform | `nrDLCarrierConfig` + `nrWaveformGenerator` |
| Custom UL waveform | `nrULCarrierConfig` + `nrWaveformGenerator` |
| Standard test model (TM) or FRC | `hNRReferenceWaveformGenerator` |
| NTN test model, RMC or FRC | `hNRNTNPresetConfig`, then `nrWaveformGenerator(ntn.Carrier)` |
| NR sidelink, carrier aggregation | The shipped example script, edited (see Shipped Examples) |
| PRACH | `nrPRACHConfig` slot loop (see PRACH below) |

**Do not use primitive-level functions** (`nrCarrierConfig` + `nrPDSCH` +
`nrOFDMModulate`), and do not mix primitive config objects (`nrPDSCHConfig`,
`nrPUSCHConfig`, `nrCarrierConfig`) with `nrWaveformGenerator` — use the
`nrWavegen*` objects. Catalog and incompatible-object table:
[references/api-reference.md](references/api-reference.md).

## Core Workflow (custom DL/UL)

1. **Create the carrier** with the simplified constructor (R2026a+). It sizes
   SCSCarriers, BandwidthParts, SSBurst/CORESET (DL), and a default PDSCH/PUSCH
   to the bandwidth:

```matlab
cfg = nrDLCarrierConfig('FR1', 20, 30);  % DL: FR1, 20 MHz, 30 kHz SCS
cfg = nrULCarrierConfig('FR1', 20, 15);  % UL: FR1, 20 MHz, 15 kHz SCS
```

   For DL, when the SSB cannot sit on the data carrier, the constructor adds a
   carrier of about 20 RB at the SSB SCS as `SCSCarriers{end}`: 15 kHz (Case A)
   for 5 MHz / 30 kHz, 30 kHz (Case B) for FR1 60 kHz, and 120 kHz (Case D) for
   FR2 60 kHz. The SSB SCS follows from `SSBurst.BlockPattern` (table in
   [critical-rules.md](references/critical-rules.md)): `nrWavegenSSBurstConfig`
   has no `SubcarrierSpacing`. Pre-R2026a, or to control the SCS-carrier count
   exactly, build manually from `nrDLCarrierConfig` (no args). For two
   numerologies (BWPs at two SCS), use
   [multi-bwp-guidance.md](references/multi-bwp-guidance.md): on R2026b+ the
   constructor takes an SCS list, `nrDLCarrierConfig('FR1', 40, [15 30])`. The waveform length is
   `NumSubframes` (default 10, one 10 ms frame). There is no `FrameDuration`.
   Change `NumSubframes` only when the task asks for another length.

2. **Customize only what the task requires** (see the rule below). Set
   non-defaults such as `cfg.PDSCH{1}.Modulation = '64QAM';`. Never *overwrite* a
   constructor-placed value with a different one (e.g. forcing `NStartBWP = 0`
   when the constructor centered it) — that breaks the validated layout. A
   multi-BWP split or an added carrier changes these values on purpose: there,
   follow the multi-BWP reference.
   **TDD:** `Period` counts the channel's own slots. The constructor's PDSCH and
   PUSCH repeat every 10 slots (5 ms at 30 kHz), and its PDCCH every slot. For a
   slot pattern over the frame, set `SlotAllocation` and `Period = 10*SCS/15` on
   the PDSCH or PUSCH and on `PDCCH{1}`, and keep every slot index below `Period`.
   A slot at or beyond `Period` is dropped without a warning.
   **Do not guess property names**: see When to Look Up Documentation below.

3. **Generate.** `validateConfig` does **not** catch channel conflicts
   (PDSCH/CSI-RS, CSI-RS/SSBurst), so always run the generator. The
   constructor's `CSIRS{1}` already clears PDCCH and the SS burst, so on a BWP
   that starts at its carrier's start a requested CSI-RS needs only `Enable = true`.
   With full-band BWPs it also needs a `CSIRSPeriod` slot in its own BWP's PDSCH
   window. Keep only enabled CSI-RS in `cfg.CSIRS`: a disabled one in front of an
   enabled one on another BWP makes the generator error.
   A CSI-RS you create, move or resize whose band holds the SS burst needs a `CSIRSPeriod` offset past the SSB slots (see
   [critical-rules.md](references/critical-rules.md)):

```matlab
[waveform, info] = nrWaveformGenerator(cfg);
```

`nrDLCarrierConfig(fr, bw, scs)` and `nrULCarrierConfig(fr, bw, scs)` size the
carrier, BWP and channels for any valid FR1 or FR2 bandwidth and SCS. Generate
from them as they are, without checking the sizes again. The no-argument constructors are different: their defaults (15 kHz, Case A SSB,
52-RB `PRBSet`) must be resized by hand. At **3 MHz / 15 kHz** (R2026a+, R2025a
rejects 3 MHz) the PBCH is punctured silently; this is expected — keep the SSB.

Check [references/critical-rules.md](references/critical-rules.md) for anything
you **change or build by hand**: a no-argument carrier, an edited
`NSizeGrid`/BWP/CORESET/`PRBSet`, a `BlockPattern` override, an added SCS carrier
or BWP, CSI-RS or PDCCH across BWPs, 2 codewords, or a partial-slot
`SymbolAllocation`.

## When to Look Up Documentation

Look up before you write, not after an error. Use the right source for the
question:

| Question | Source |
|---|---|
| What is the property called? What values does it take? (e.g. PUCCH formats, SRS) | `properties(obj)` or `help <object>`. Also use this after an "Unrecognized property" or "not a recognized parameter" error, instead of another guess. |
| Why was this value rejected? What other properties limit it? What changed in this release? | The object's reference page. Load the `matlab-read-documentation` skill and use its fast path for a known reference page. |
| How do I build this kind of waveform from start to finish? | The example page for the task, from [references/documentation-links.md](references/documentation-links.md). |

`help` lists names, defaults and allowed values. It does not list the rules
between properties (for example, `NumLayers` 5 to 8 needs two codewords) or the
version history. Fetch the reference page when you get a value error, or before
you set a property whose valid range depends on another property.

Fetch only the property you need. Both scripts print their full output, so wrap
them in `evalc`. `baseUrl` is the documentation of the installed release:

```matlab
% evaluate_matlab_code, project_path = <matlab-read-documentation>/scripts
evalc('[~,~,baseUrl] = fetch_product_index(''5g'');');   % installed release
evalc('page = fetch_doc_page(baseUrl + "ref/nrwavegenpdschconfig.html");');
regexp(page, '(?<!\w)NumLayers — .*?Data Types', 'match', 'once')
```

Use the object name in lowercase in the URL. 5G Toolbox objects have no
namespace, so you can build the URL directly. Do not guess example-page URLs.
Take the path from documentation-links.md and join it to `baseUrl`.

## Set Only What the Task Requires

Set every property the task requires — including parameters **forced** by a
requested feature, even when the prompt never names them — and nothing else. For
example, 2 codewords → `NumLayers` 5–8 → a DM-RS that supports more than 4 ports
(see [Critical Rules](references/critical-rules.md)); a requested CSI-RS →
`CSIRS{1}.Enable = true` (off by default). These are required, not over-config.
`SSBurst` is already enabled by default, so a requested SS burst needs no
`Enable` line.

## Shipped Examples

These areas have no public generator function. The helpers come with a shipped
example and are not on the path, so search, `which` and guessed names find
nothing. Each area's helpers come from the example named here:

| Area | Example name | Release | Entry point | Reference |
|------|---------------------------------------------|---------|-------------|-----------|
| Terrestrial TM, FRC | `NRTestModelWaveformGenerationExample` | R2024b+ | `hNRReferenceWaveformGenerator` | [test-models-and-frc.md](references/test-models-and-frc.md) |
| NTN presets | `NewRadioNTNPresetWaveformGenerationExample` | R2026b+ | `hNRNTNPresetConfig` | [ntn-presets.md](references/ntn-presets.md) |
| NR sidelink | `NRSidelinkVectorWaveformGenerationExample` | R2024b+ (S-SSB and PSFCH: R2026b+) | Edited copy of the example script | [sidelink.md](references/sidelink.md) |
| Downlink CA | `NRDownlinkCarrierAggregationExample` | R2024b+ | Edited copy of the example script | [carrier-aggregation.md](references/carrier-aggregation.md) |
| SIB1 (CORESET 0, SI-RNTI PDCCH) | `NRCellSearchMIBAndSIB1RecoveryExample` | R2024b+ | `hSIB1WaveformConfiguration` | [sib1.md](references/sib1.md) |

Check `version('-release')` first. Before R2026b there is no NTN preset
example: say so, and do not build NTN presets by hand.

Set up in the session, not in the task script. The task script's only setup is
its first line, which puts the example's helper folder on the path. Save the
script in the current folder, copy the helpers it calls with `copyExampleHelpers`
(`scripts/copyExampleHelpers` in this skill's folder, the folder that holds this
SKILL.md), and run the script by name:

```matlab
% First line of the task script (example name from the table):
addpath(fullfile(fileparts(mfilename("fullpath")), "helpers", "NRTestModelWaveformGenerationExample"))

% In the session, after the script is saved:
skillDir = "<folder that holds this SKILL.md>";   % the real path, not this text
addpath(fullfile(skillDir, "scripts"))   % session only, for the skill's functions
copyExampleHelpers("NRTestModelWaveformGenerationExample", "myTMWaveform.m");
rmpath(fullfile(skillDir, "scripts"))
myTMWaveform
```

`copyExampleHelpers` sets up the example in a temporary folder, copies the helper
files the script calls into `helpers/<example>/` (replacing older copies with this
release's version), and removes the temporary folder. Call it again in every new
task, after the script is written, even when `helpers/<example>/` already holds
the files: only this call compares them with the installed release. It leaves
identical copies alone and keeps a differing one in `previous/`. The script runs
by name from its folder (also without a desktop), and the project folder stays
portable. The script's first line keeps its helper folder on the session path.
Before a task with a different example, remove the earlier one with `rmpath(fullfile(pwd, "helpers", "<example>"))`:
the TM and CA folders both hold an `hNRReferenceWaveformGenerator`.

- Do not set up an example yourself to read its API. The area's reference gives
  the calls, and after `copyExampleHelpers` a helper's help is
  `help(fullfile("helpers", "<example>", "<helper>.m"))`.
- Save the task script under a name that is not taken (Conventions step 3). If
  `copyExampleHelpers` warns that it kept previous versions in
  `helpers/<example>/previous/`, or that a file next to the script has a
  helper's name, tell the user.
- If the helper rejects the request (for example an undefined BW/SCS pair), tell
  the user what it supports, from its error or the area's reference, and offer
  the nearest supported setting. Do not build a look-alike by hand. Remove what
  this task created for it: the script, and `helpers/<example>/` if the task
  created that folder. Restore a user's file that you edited for it.
- If `copyExampleHelpers` or `readExampleScript` fails inside `setupExample` with a file write error
  (for example on `examples.xml` while other MATLAB sessions run), run it once
  more. Do not build the helpers by hand.
- If `copyExampleHelpers` or `readExampleScript` stops because it cannot get the
  example files, give the user the two options from its message: connect to the
  internet, or install the documentation for this release. Do not build the
  waveform by hand. Custom DL/UL waveforms and PRACH need no example files, so
  they still work.

For sidelink and CA, the task script is an edited copy of the example script. Read
its code with `scripts/readExampleScript` (in this skill's folder), never with the
Live Editor, as the area's reference shows.

Never hardcode an install or home path, and never use `wirelessWaveformApp.internal.*`
(internal, absent on a clean install). Values that the example or preset sets
(for example a per-carrier `NCellID` or a `Label`) are the reference setup:
keep them, and change only what the task asks for. Open the area's reference
from the table.

## PRACH

`nrWaveformGenerator` has no PRACH, and `nrWavegenPRACHConfig` does not exist.
Build it with `nrPRACHConfig` in a loop over **PRACH slots** (`prach.NPRACHSlot`,
because `nrPRACHConfig` has no `NSlot` and a PRACH slot is not a carrier slot),
every allowed `ActivePRACHSlot` and every `TimeIndex`. Fill
`nrPRACHGrid(carrier,prach)` at `nrPRACHIndices`, and modulate with
`nrPRACHOFDMModulate`, placing the PRACH slots back to back (their length varies for
formats 1 and 2). Copy the setup, the call and its check, the `prachWaveform` local
function and the PRACH RB lookup from [prach.md](references/prach.md) into a script
file, and keep the PUSCH `PRBSet` clear of the
PRACH RBs, which shift with `FrequencyIndex`.

## Common Patterns

Copy-ready, verified code for common single-carrier waveforms (R2026a+; before that,
build from the no-argument constructor as in step 1).

### Basic DL waveform

```matlab
% 20 MHz, 30 kHz SCS downlink waveform with 64QAM PDSCH
cfg = nrDLCarrierConfig('FR1', 20, 30);
cfg.PDSCH{1}.Modulation = '64QAM';       % non-default (the default is QPSK)

[waveform, info] = nrWaveformGenerator(cfg);

% Plot resource grid. SSBurst (enabled by default) lives in a SEPARATE
% grid (info.ResourceGridSSBurst, R2026a+), so plot both the BWP data grid
% and the SS burst.
figure; tiledlayout(1,2);
nexttile; imagesc(abs(info.ResourceGrids(1).ResourceGridBWP(:,:,1)));
axis xy; xlabel('OFDM Symbols'); ylabel('Subcarriers'); title('DL Resource Grid (BWP)'); colorbar;
nexttile; imagesc(abs(info.ResourceGridSSBurst.ResourceGrid(:,:,1)));
axis xy; xlabel('OFDM Symbols'); ylabel('Subcarriers'); title('SS Burst Grid'); colorbar;
```

### Basic UL waveform

```matlab
% 20 MHz, 15 kHz SCS uplink waveform with QPSK PUSCH
cfg = nrULCarrierConfig('FR1', 20, 15);
cfg.PUSCH{1}.Modulation = 'QPSK';         % explicit per request (also the default)

[waveform, info] = nrWaveformGenerator(cfg);
```

### Power spectrum

For the power spectrum (rather than the resource grid), pass the waveform and
its sample rate to `pspectrum` — `sr` puts the frequency axis in real Hz:

```matlab
sr = info.ResourceGrids(1).Info.SampleRate;
figure;
pspectrum(waveform(:,1), sr);   % first antenna; sr -> Hz frequency axis
title('5G NR Waveform Power Spectrum');
```

`pwelch` also works and needs the sample rate. `spectrumAnalyzer` opens a scope
window, which only shows in an interactive session and cannot be saved with
`exportgraphics`.

## References

Each file has copy-ready, verified code. Open the one the task needs directly;
they are all listed here or in the Shipped Examples table, so there is no need
to list the skill folder.

- [references/narrow-band-manual-config.md](references/narrow-band-manual-config.md)
  — 11-RB carriers (5 MHz/30 kHz, 10 MHz/60 kHz) built **without** the simplified
  constructor. Skip it when you use the constructor.
- [references/multi-bwp-guidance.md](references/multi-bwp-guidance.md) — multi-BWP
  and multi-numerology layouts
- [references/multi-bwp-pre-r2026b.md](references/multi-bwp-pre-r2026b.md) — the
  same layouts built on R2024b–R2026a
- [references/prach.md](references/prach.md) — PRACH slot loop and PRACH RB lookup
- [references/api-reference.md](references/api-reference.md) — full API catalog,
  `info` output fields, correct property names

## Conventions

- **After generating**, unless the user asks otherwise:
  1. Tell the user the waveform variable name and that it is in the workspace
  2. Plot `info.ResourceGrids(k).ResourceGridBWP` (one per BWP; `ResourceGridInCarrier` only for a full-carrier view). The SS burst is a **separate grid**: when it is enabled and asked for, also plot `info.ResourceGridSSBurst.ResourceGrid` (R2026a+). Before R2026a `info` has no SS burst grid, and the SSB is in no other grid: tell the user, and plot the BWP grids only
  3. Save the code as a `.m` script. Never overwrite a file that is already in the user's folder: choose a new name, or ask. The exception is a file the user names and asks you to change, but not one in `helpers/<example>/`, which the next `copyExampleHelpers` call replaces (say so to the user). In an interactive session, open it with `edit('scriptName.m')`. Skip `edit` when MATLAB runs without a desktop (`matlab -batch`): it errors from R2026a and does nothing before.
- **Property names:** `DMRSPower` (not PowerDMRS), `PTRSPower` (not PowerPTRS), `NSizeGrid` (not NRB), `ChannelBandwidth` (not Bandwidth)
- Every channel and signal list is a **cell array** (`{}`): `SCSCarriers`, `BandwidthParts`, `CORESET`, `SearchSpaces`, `PDCCH`, `PDSCH`, `CSIRS`, `PUSCH`, `PUCCH`, `SRS`. Only `SSBurst` is a **direct object** (`.`)
- Use `tiledlayout`/`nexttile` for multi-panel figures; label axes with units and add titles
- Comment non-obvious, interdependent choices (why this `NSizeGrid`, why SSBurst is disabled, why this `AggregationLevel`)

----

Copyright 2026 The MathWorks, Inc.

----

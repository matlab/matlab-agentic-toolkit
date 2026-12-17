# Downlink Carrier Aggregation

Example `5g/NRDownlinkCarrierAggregationExample` (R2024b+). The helpers come from `copyExampleHelpers` (Shipped Examples in SKILL.md). Do not set up the example yourself. Values verified on R2026b and R2025a.

The example generates each component carrier (CC) with
`hNRReferenceWaveformGenerator`, computes the CC spacing per TS 38.104
5.4.1.2, resamples the CCs to one rate and combines them with
`comm.MultibandCombiner`. The task script is an edited copy of the example script
(setup in the Shipped Examples section of SKILL.md). Edit the parameter block:

- `frequencyRange`, `channelBandwidths`, `SCSs`, `modulations`, `nCellIDs`
  (one per CC), `duplexMode` (`'TDD'` for unpaired bands such as n78),
  `numSubframes`. The example needs at least 2 CCs, and every vector has one
  value per CC. `modulations` picks the DL FRC of each CC
  (`DL-FRC-<FR>-<modulation>`, `'1024QAM'` also works in FR1), so a CC cannot
  carry a test model, and each BW/SCS pair must be valid for the FRC.
- `channelRaster`: 15, 60 or 100 kHz, from the band's row in TS 38.104 Table
  5.4.2.3-1. Use 15 for a band that has a 15 kHz ΔF<sub>Raster</sub> entry (for
  example n41, n77, n78, n79 and n90), 100 for the other FR1 bands, and 60 for
  FR2. The example's default of 100 is wrong for those bands: 60 + 40 + 40 MHz
  at 30 kHz in n78 gives 49.92 and 39.96 MHz at a 15 kHz raster, but 49.80 and
  39.90 MHz at 100 kHz.
- `ccSpacings = []` lets the example compute the standard spacing. After the
  run, `ccSpacings` holds the spacings in MHz and `SR` the sample rate.
- For a generate-only task (the usual case), delete from `% Verify carrier of
  interest ID` up to the first local `function` (the CC extraction and EVM
  part), and delete the local function `hNRCarrierAggregationStopband`, which
  only that part uses. Keep the other local functions.

Match each line with a pattern, and check that the edit changed the code:

```matlab
code = readExampleScript("NRDownlinkCarrierAggregationExample");
new  = regexprep(code, 'channelRaster\s*=\s*\d+;', 'channelRaster = 15;', 'once');
assert(new ~= code, "The edit did not change the script.")
```

`code` is a string scalar. Edit it with `regexprep`, `extractBefore` or
`extractAfter`, or convert it with `char(code)` before you index it: `code(1:n)`
errors on a string.

`readExampleScript` is in the skill's `scripts/` folder (next to SKILL.md). It
reads the `.m` from R2026a and the `.mlx` before R2026a, without the Live Editor.
Do not use `matlab.desktop.editor` or `export`: they fail without a desktop. Write
the edited code with `writelines` to the current folder, with the helper path
line from SKILL.md as its first line, call `copyExampleHelpers` on it, run it by
name and open it with `edit`. Run the read-and-edit code once in the session. It is not part of the result: the saved task script is the edited example code, never a script that reads, edits or writes another script.
The example code assigns many variables (`table`, `k`, `L`,
`cfg`, `info` and others), so add your own lines after it without reusing those
names.

Spacing rule: read the minimum guard band of **every** CC from the table at the
common SCS configuration μ0, not at each CC's own SCS. μ0 is the largest SCS
configuration that the band supports for both CC bandwidths (TS 38.104 5.4.1.2).
The example sets it as `SCSConfig`: in FR1, 2 (60 kHz) unless a CC is 5 MHz
(then 1), and 3 in FR2. That is right for bands with 60 kHz SCS, such as n78.
For an FR1 band without 60 kHz (for example n28 or n71), change `SCSConfig = 2;`
to `SCSConfig = 1;` in the script. Example: n78, 40 MHz at 30 kHz plus 20 MHz at
15 kHz gives 29.70 MHz. Guard bands at each CC's own SCS, or μ0 = 1 in n78, give
wrong spacings.

Combine with `comm.MultibandCombiner` (the `FrequencyOffsets` are the CC
centers). Do not shift CCs with a hand-written complex exponential.

The example sets a distinct `NCellID` per CC and a `Label`. These are part of
the reference setup, not over-configuration.

----

Copyright 2026 The MathWorks, Inc.

----

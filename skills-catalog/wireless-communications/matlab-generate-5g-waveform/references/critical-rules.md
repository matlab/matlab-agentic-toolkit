# Critical Rules

These parameter constraints cause the most errors. An unedited
simplified-constructor config (`nrDLCarrierConfig(fr, bw, scs)` /
`nrULCarrierConfig(fr, bw, scs)`) already satisfies them; check the ones that
apply to anything you change, or to a no-argument (manual) build, before calling
`nrWaveformGenerator`. Apply only the fixes your layout needs, and leave
everything else at its default.

## NSizeGrid Must Match Channel Bandwidth

Look up `NSizeGrid` from the bandwidth tables. The simplified constructor
(R2026a+) handles this automatically. From R2026a, read the tables in MATLAB:

```matlab
nrDLCarrierConfig.FR1BandwidthTable
nrDLCarrierConfig.FR2BandwidthTable
```

These properties do not exist before R2026a. On R2024b–R2025b, take the values
from TS 38.101-1 Table 5.3.2-1 (FR1) or TS 38.101-2 Table 5.3.2-1 (FR2). A task
that already copied the TM helper can also read
`hNRReferenceWaveformGenerator.FR1BandwidthTable` (`FR2BandwidthTable`), which has
no 3 MHz column before R2026a.

## BWP Must Fit Within SCS Carrier

```
NStartBWP >= NStartGrid
NStartBWP + NSizeBWP <= NStartGrid + NSizeGrid
```

The BWP `SubcarrierSpacing` must exactly match one SCS carrier's
`SubcarrierSpacing`.

## CORESET Must Fit Within BWP

Each bit in `FrequencyResources` is a group of **6 RBs**. The groups are aligned
to common RB 0, so the first group starts `mod(-NStartBWP, 6)` RBs into the BWP.
With an explicit `CORESET.RBOffset` (default `[]`), the first group starts
`RBOffset` RBs into the BWP instead, so use it in place of `mod(-NStartBWP, 6)`.
The CORESET fits when the group of the **last** bit set to 1 ends inside the BWP:

```
mod(-NStartBWP, 6) + 6 * find(FrequencyResources, 1, 'last') <= NSizeBWP
```

With `NStartBWP` a multiple of 6 (such as 0), at most `floor(NSizeBWP / 6)` bits
fit. Trailing zeros are implied, so a short vector is enough. The CORESET has
`sum(FrequencyResources) * Duration` CCEs, which must cover the PDCCH
`AggregationLevel` and every level with candidates in the search space's
`NumCandidates` (`cfg.SearchSpaces{k}.NumCandidates`, for levels 1, 2, 4, 8 and
16, default `[8 8 4 2 1]`). For a small CORESET, lower `PDCCH{k}.AggregationLevel`
and set the unusable `NumCandidates` entries to 0 (for example `[8 8 4 2 0]` for
8 CCEs). With the default interleaved mapping, `Duration` 1 or 3 also needs an
even `sum(FrequencyResources)`, because the REG count must be a multiple of
`REGBundleSize * InterleaverSize` (6 * 2). Otherwise set
`CCEREGMapping = 'noninterleaved'`. For narrow bandwidths at `NStartBWP = 0`:

| NSizeBWP | Max bits | Example FrequencyResources |
|----------|----------|---------------------------|
| 11       | 1        | `1` |
| 24       | 4        | `[1 1 1 1]` |
| 51       | 8        | `ones(1,8)` |

After you shrink the BWP that carries PDCCH (a multi-BWP split, or any
`NSizeBWP` or `NStartBWP` change), check the CORESET again with the rule above.
The constructor's CORESET spans up to 48 RB, so it needs `mod(-NStartBWP, 6) + 48`
RB: 48 on a 6-RB boundary, up to 53 off it. Half the band below 20 MHz at 15 kHz,
or below 40 MHz at 30 kHz, no longer holds it. This trims it and its PDCCH to the
BWP (default `Duration` 2 and `RBOffset`):

```matlab
bwp = cfg.BandwidthParts{1};                      % the BWP that carries PDCCH{1}
nBits = floor((bwp.NSizeBWP - mod(-bwp.NStartBWP, 6)) / 6);
assert(nBits > 0, "BWP 1 has no whole 6-RB CORESET group, so it cannot carry PDCCH.")
fr = cfg.CORESET{1}.FrequencyResources;
if find(fr, 1, 'last') > nBits                    % the CORESET does not fit
    cfg.CORESET{1}.FrequencyResources = fr(1:nBits);
    nCCE = sum(fr(1:nBits)) * cfg.CORESET{1}.Duration;
    assert(nCCE > 0, "No CORESET group is set inside BWP 1. Set FrequencyResources(1:" + nBits + ").")
    levels = [1 2 4 8 16];
    cfg.PDCCH{1}.AggregationLevel = min(cfg.PDCCH{1}.AggregationLevel, max(levels(levels <= nCCE)));
    nc = cfg.SearchSpaces{1}.NumCandidates;
    nc(levels > nCCE) = 0;                        % no candidates at levels above the CCE count
    cfg.SearchSpaces{1}.NumCandidates = nc;
end
```

## SSB Carrier Must Be at Least 20 RBs (Except at 3 MHz, R2026a+)

The SCS carrier at the SSB numerology must have `NSizeGrid >= 20`, except at
`ChannelBandwidth = 3` (below). Otherwise generation errors (*"SCS carrier
associated with the SSB must be 20 resource blocks or wider"*).

**3 MHz exception: the PBCH is punctured.** 3 MHz needs R2026a+ (R2025a rejects
it in the constructor and in the TM helper). At 3 MHz the 15 kHz carrier is only
15 RBs, yet the Case A SSB is accepted and generation succeeds **silently**: the
20-RB (240-subcarrier) SSB is cut to the carrier, so
PSS and SSS stay intact but about half the PBCH REs (including PBCH DM-RS) are
punctured. This is 3GPP-sanctioned (Rel-17 3 MHz channel), not a bug — keep the
SSB; do not disable it or move it to a wider carrier (the puncture affects PBCH
decoding margin and SSB power measurements). The same 15-RB carrier at any wider `ChannelBandwidth`
errors.

| BlockPattern | SSB SCS |
|-------------|---------|
| Case A      | 15 kHz  |
| Case B      | 30 kHz  |
| Case C      | 30 kHz  |
| Case D      | 120 kHz |
| Case E      | 240 kHz |
| Case F      | 480 kHz |
| Case G      | 960 kHz |

**When the user does not specify SSB parameters**, choose a BlockPattern that
matches the user's SCS carrier so no extra carrier is needed: 15 kHz → Case A,
30 kHz → Case B, 60 kHz → Case B in FR1 or Case D in FR2 (add a 30 kHz or
120 kHz carrier if none exists, placed as in the snippet below), 120 kHz → Case D.

**When the user explicitly requests SSB parameters** that require a different
SCS than the main carrier, add a dedicated SCS carrier for the SSB:

```matlab
% Example: user wants Case A (15 kHz SSB) on a 30 kHz carrier
ssbSCS = 15;
cfg.SSBurst.BlockPattern = 'Case A';
scs = cellfun(@(c) c.SubcarrierSpacing, cfg.SCSCarriers);
if ~any(scs == ssbSCS)                       % one SCS carrier per spacing only
    highestSCSCarrier = cfg.SCSCarriers{scs == max(scs)};   % Point A centers this carrier
    ctr = (highestSCSCarrier.NStartGrid + highestSCSCarrier.NSizeGrid/2) ...
        * highestSCSCarrier.SubcarrierSpacing/ssbSCS;       % its center, in SSB-SCS RBs
    ssbCarrier = nrSCSCarrierConfig;
    ssbCarrier.SubcarrierSpacing = ssbSCS;
    ssbCarrier.NSizeGrid = 20 + (ctr ~= round(ctr));        % 20 RB minimum, 21 if the center is on a half RB
    nStart = ctr - ssbCarrier.NSizeGrid/2;                  % centered on it
    assert(nStart >= 0 && nStart == round(nStart), ...
        "No 20- or 21-RB SSB carrier is centered on this carrier. See the notes below the snippet.")
    ssbCarrier.NStartGrid = nStart;
    cfg.SCSCarriers{end+1} = ssbCarrier;
end
```

The constructor centers its added carrier the same way (FR1 60 kHz with Case B,
FR2 60 kHz with Case D), and Case A on a 30 kHz carrier generates with it up to
100 MHz. More settings go with it:

- In FR2, set `cfg.SSBurst.SubcarrierSpacingCommon = 60` (or 120). The default
  15 errors in FR2. A no-argument carrier also needs a 64-bit
  `cfg.SSBurst.TransmittedBlocks` in FR2, for example `[1 zeros(1,63)]`.
- For FR1 60 kHz up to 60 MHz, set `cfg.PDCCH{1}.Period = 2` so that the PDCCH
  clears the SSB slots (the constructor sets it up to 70 MHz). Set it if
  generation reports `(PDCCH{1}, SSBurst)`.

On R2026a+, `nrDLCarrierConfig(fr, bw, scs)` holds these values, so read them
from it. An SSB SCS above every carrier's (Case B or C on a 15 kHz carrier)
makes the new carrier the highest, so Point A centers it instead. The snippet
then works at 10, 20, 30, 40 and 50 MHz. At 15 and 25 MHz the assert fires:
remove one RB from the 15 kHz carrier (`NSizeGrid` 78 or 132) and run the
snippet again. 5 MHz cannot hold a 30 kHz SSB carrier, nor FR2 50 MHz a 240 kHz
(Case E) one. Case C from 10 to 25 MHz clashes with the PDCCH (`(PDCCH{1}, SSBurst)`): keep the PDCCH out of slot 0
with `cfg.PDCCH{1}.SlotAllocation = 1` and `cfg.PDCCH{1}.Period = 2`. For any
other failing layout, place the carriers with the centering rule in
[multi-bwp-pre-r2026b.md](multi-bwp-pre-r2026b.md) and re-run.

A carrier that already has the SSB SCS (for example the one the constructor adds
at 5 MHz / 30 kHz) hosts the SSB, and it must have 20 RB or more.

An 11-RB data carrier (5 MHz / 30 kHz, 10 MHz / 60 kHz) cannot host the SSB
itself, but a separate 20-RB SSB carrier still fits the channel — that is what
the simplified constructor builds (see
[narrow-band-manual-config.md](narrow-band-manual-config.md)). **Disable
SSBurst** (`cfg.SSBurst.Enable = false`) only when the task wants a
single-carrier layout or no SSB.

## Point A Centering Constrains Multi-Carrier Layouts

When multiple SCS carriers coexist, Point A centers the **highest-SCS carrier**, and
every lower-SCS carrier must fit around that Point A. Keep each carrier at its
bandwidth-table maximum and move the highest-SCS carrier's `NStartGrid` instead of
shrinking the lower one. For example, at 40 MHz the 15 kHz carrier keeps all 216 RB at
`NStartGrid = 0` when the 106-RB 30 kHz carrier moves to `NStartGrid = 1`. With the
30 kHz carrier left at 0, the 15 kHz carrier fits only 214 RB. The R2026b SCS-list
constructor makes this shift for you. For hand-built layouts, use the centering rule in
[multi-bwp-pre-r2026b.md](multi-bwp-pre-r2026b.md) and check the result with
`validateConfig(cfg)`.

## CSI-RS Must Not Conflict With Other Channels

Within the same BWP, `nrWaveformGenerator` rate-matches PDSCH around CSI-RS, but
CSI-RS still conflicts with DM-RS, PDCCH (the CORESET symbols) and SSBurst. A
CSI-RS covers `NumRB` RBs (default 52, not the whole BWP) from `RBOffset`.
`RBOffset` counts from the **SCS carrier's start** (`NStartGrid`), not from the BWP
start, so a CSI-RS that starts at the BWP start has
`RBOffset = NStartBWP - NStartGrid`. RBs outside the BWP are dropped without an
error or warning, so count the REs of every enabled CSI-RS after generating, as
the last lines of the example below do (on any release). `info.WaveformResources.CSIRS`
keeps an entry even for a CSI-RS that maps no REs, so its size proves nothing, and
its order is not the order of `cfg.CSIRS`. Put only enabled CSI-RS in `cfg.CSIRS`,
and replace the list rather than append to the constructor's disabled `CSIRS{1}`.
A disabled CSI-RS in front of an enabled one on another BWP makes
`nrWaveformGenerator` error, so for a CSI-RS on BWP 2 only, set
`cfg.CSIRS = {csirs2}`. Across BWPs that overlap in
frequency, a CSI-RS can also collide with the other BWP's PDSCH. When the bands
only partly overlap, fix that with `NumRB` and `RBOffset`. When the other BWP's
PDSCH covers the whole CSI-RS band (the full-band TDD layout in
`multi-bwp-guidance.md`), separate them in time: put the CSI-RS in a slot of its
own BWP's PDSCH window with `CSIRSPeriod`, for example `[10*SCS/15 1]` there
(once per 10 ms in slot 1, with `SCS` that BWP's spacing). Example
(R2026b+, the FDD split from `multi-bwp-guidance.md`):

```matlab
cfg = nrDLCarrierConfig("FR1", 40, [15 30]);   % R2026b+
cfg.BandwidthParts{1}.NSizeBWP = 108;                                          % 15 kHz, CRB 0..107
cfg.BandwidthParts{2}.NStartBWP = 54;   cfg.BandwidthParts{2}.NSizeBWP = 53;   % 30 kHz, CRB 54..106
cfg.PDSCH{2} = cfg.PDSCH{1};
cfg.PDSCH{2}.Label = 'PDSCH2';
cfg.PDSCH{2}.RNTI = 2;
cfg.PDSCH{1}.PRBSet = 0:107;
cfg.PDSCH{2}.BandwidthPartID = 2;
cfg.PDSCH{2}.PRBSet = 0:52;

% Start from the constructor's CSI-RS: its SymbolLocations clears PDCCH
% (a new nrWavegenCSIRSConfig defaults to symbol 0, on the CORESET).
csirs1 = cfg.CSIRS{1};       % BWP 1 (BandwidthPartID default 1 — don't restate it)
csirs1.Enable = true;        % the constructor ships CSI-RS disabled
csirs1.NumRB = 108;          % all of BWP 1 (its carrier and BWP both start at 0)

csirs2 = csirs1;
csirs2.Label = 'CSIRS2';     % the copy keeps 'CSIRS1'
csirs2.BandwidthPartID = 2;  % set only where it differs from the default 1
csirs2.NumRB = 53;
csirs2.RBOffset = cfg.BandwidthParts{2}.NStartBWP - cfg.SCSCarriers{2}.NStartGrid;   % 53, BWP 2's start

csirs1.CSIRSPeriod = [10 1]; % the SSB (block 0, slot 0) is inside this band: use slot 1
cfg.CSIRS = {csirs1, csirs2};

[waveform, info] = nrWaveformGenerator(cfg);
nRE = arrayfun(@(c) sum(arrayfun(@(y) numel(y.SignalIndices), c.Resources)), info.WaveformResources.CSIRS);
assert(nnz(nRE > 0) == nnz(cellfun(@(c) c.Enable, cfg.CSIRS)), ...
    "A CSI-RS maps no REs. Check its NumRB and RBOffset against its BWP.")
```

The CSI-RS/SSBurst clash is **wider than it looks**: across different SCS (SSBurst
Case A 15 kHz vs CSI-RS on a 30 kHz BWP) one SSB symbol maps to several on the CSI-RS
grid, so a small SSB footprint forbids a broad band and a mid-slot guess (e.g. 8) lands
inside it. Check every CSI-RS on any BWP; resolve in order, then **re-run
`nrWaveformGenerator` to confirm clean**: (1) **`CSIRSPeriod`** *(most robust)* — steer
CSI-RS to a slot after the SSBs. For Cases A to C, SSB block `b` (0-based) is in slot
`floor(b/2)` of the SSB numerology, so the offset in CSI-RS slots must be at least
`ceil((floor(bLast/2) + 1) * SCS_CSIRS / SCS_SSB)`, where `bLast` is the last block
set in `TransmittedBlocks`. A no-argument `nrDLCarrierConfig` transmits blocks 0 to 3
(offset 2 or more at the same SCS), and the simplified constructor transmits block 0
only (block 1 at 3 MHz, offset 1 in both cases, also for the FR2 Case D default).
For other Case D to G block sets, try the offset and re-run. With `SSBurst.Period`
10 ms or more, `[10 5]` clears up to 8 blocks at the same SCS. A 5 ms `Period`
repeats the SSBs 5 ms later, so the CSI-RS slot must also clear the repeat (at
15 kHz: 2 to 4 or 7 to 9 for blocks 0 to 3, and 4 or 9 for 8 blocks). (2)
**`NumRB`/`RBOffset`** — a region clear of the SSBurst carrier; (3) **`SymbolLocations`**
*(last resort)* — place at the slot **end** (`13`/`12`), never mid-slot. Keep CSI-RS
off the CORESET symbols (0–1 by default) so the same placement also clears PDCCH — no
need to touch the unrequested PDCCH. A new `nrWavegenCSIRSConfig` defaults to
`SymbolLocations = 0`, which lands on the CORESET and conflicts with PDCCH. The
simplified constructor's (disabled) `CSIRS{1}` instead holds a layout-specific symbol
(3, 4, or 6) that clears both PDCCH and SSBurst, so just enabling it generates cleanly.
Resizing it (`NumRB`/`RBOffset`) can reopen the SSBurst clash, so re-run.

## PDCCH Conflicts With PDSCH Across BWPs or RNTIs

Within the same BWP and RNTI, `nrWaveformGenerator` automatically reserves
REs for PDCCH (via the CORESET region). PDCCH conflicts with PDSCH when:

- They are on **different overlapping BWPs**
- They have **different RNTIs** on the same BWP

To resolve, separate them in time (`SymbolAllocation`, `SlotAllocation`) or
frequency (`PRBSet`).

## PDSCH/PUSCH PRBSet Must Fit Within BWP

Every RB in `PRBSet` must lie inside the BWP:

```
max(PRBSet) < NSizeBWP
```

**Set `PRBSet` when it does not already fit the BWP** — `PRBSet = 0:NSizeBWP-1`
for full-band. The default `0:51` (no-argument build, new `nrWavegenPDSCHConfig` /
`nrWavegenPUSCHConfig`) overflows any BWP under 52 RBs (e.g. 51-RB 20 MHz / 30 kHz),
and so does an old range after you shrink `NSizeBWP` or move a copied channel to a
smaller BWP. Over-range is invalid (through R2026a it errors; R2026b silently
clips). The simplified constructor's PDSCH/PUSCH, and copies kept on the same BWP,
already fit — do not restate their `PRBSet`. `PRBSet` sets frequency allocation
only — waveform length is fixed by bandwidth, SCS, and `NumSubframes`.

## Partial-Slot PUSCH/PDSCH Needs Mapping Type B

With mapping type A (the default), a PUSCH must start at symbol 0 and span at
least 4 symbols, or `nrWaveformGenerator` errors. A type-A PDSCH carries its
first DM-RS at symbol `DMRSTypeAPosition` (2 by default). An allocation that
starts after that symbol generates with no DM-RS, and MATLAB only warns. For a
later or shorter allocation, for example a `[12 2]` PUSCH in a TDD special slot,
set `MappingType = 'B'`. Full-slot and default allocations keep type A: do not
restate it.

## Two Codewords Need 5–8 Layers and a Matching DM-RS

A PDSCH or PUSCH carries 2 codewords only when `NumLayers` is 5–8 (TS 38.211
Table 7.3.1.3-1; 8-layer PUSCH is Rel-18 UL MIMO). The default DM-RS (type 1,
single-symbol) supports only 4 ports, so `NumLayers > 4` errors unless the DM-RS
is also changed:

| `DMRSConfigurationType` | `DMRSLength` | Max layers |
|---|---|---|
| 1 (default) | 1 (default) | 4 |
| 1 | 2 | 8 |
| 2 | 1 | 6 |
| 2 | 2 | 8 (max) |

```matlab
cfg.PDSCH{1}.NumLayers = 8;          % 2 codewords need 5–8 layers
cfg.PDSCH{1}.DMRS.DMRSLength = 2;    % default DM-RS caps at 4 ports
```

The same two lines apply to `cfg.PUSCH{1}` in an `nrULCarrierConfig`. A 2-codeword
PUSCH also needs `TransformPrecoding = false` (the default); transform precoding
supports only one codeword.

The DM-RS change is task-required, not over-config. `nrWaveformGenerator`
sizes the antenna count to `NumLayers` automatically.

## PDCCH Links Through SearchSpace to CORESET

`PDCCH.SearchSpaceID` must match the `SearchSpaceID` of an entry in
`cfg.SearchSpaces` (a cell array), whose `CORESETID` must match a `CORESET`.
All IDs must exist.

----

Copyright 2026 The MathWorks, Inc.

----

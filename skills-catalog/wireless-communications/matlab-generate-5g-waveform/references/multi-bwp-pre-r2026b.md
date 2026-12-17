# Multi-BWP Builds Before R2026b

Dual-numerology builds for R2026a and R2024b–R2025b.

## Choosing a build approach (by release)

Use the seeded scalar constructor on R2026a; use the fully manual build only on
R2024b–R2025b.

| Approach | Floor | Why |
|----------|-------|-----|
| **Seeded scalar constructor** — scalar constructor seeded with the **highest** SCS, then add the lower-SCS carrier manually | R2026a | The constructor places the highest-SCS carrier, so you never fight the Point A centering constraint. |
| **Fully manual** — default-construct, then assign two `SCSCarriers` + two `BandwidthParts` | R2024b–R2025b | The only route before R2026a. |

**The centering constraint:** `nrWaveformGenerator` positions Point A so the
**highest-SCS carrier is centered within the channel**, then requires
guardbands. Hand-sizing carriers that ignore this raises *"ChannelBandwidth too
small to fit all carriers."*

Both builds below use the **FDD** separation. For TDD or Hybrid, keep the BWPs
full-band or partly overlapping and schedule the PDSCHs in disjoint slots, with
the `Period` rule and the PDCCH lines of the TDD variant in
`multi-bwp-guidance.md`.
The manual build has the same roles as that file (BWP 1 is 15 kHz). The seeded
build **swaps** them: BWP 1, `PDSCH{1}` and the PDCCH are the 30 kHz ones, and
`PDSCH{2}` is on the 15 kHz BWP 2. For TDD there, keep both BWPs full-band: set
`bwp15.NSizeBWP = scs15.NSizeGrid`, and replace the "Shrink the 30 kHz BWP"
block (its comment and three code lines) with `cfg.BandwidthParts{1}.NStartBWP = cfg.SCSCarriers{1}.NStartGrid;` (the
BWP must follow its shifted carrier). BWP 1 then no longer starts at 0, so add
the CORESET fit snippet from `critical-rules.md` at every bandwidth (without it,
10 to 20 MHz fail on the CORESET). Then add:

```matlab
cfg.PDCCH{1}.SlotAllocation = 0:5;   cfg.PDCCH{1}.Period = 20;   % 30 kHz slots 0..5 = 0..3 ms
cfg.PDSCH{1}.SlotAllocation = 0:5;   cfg.PDSCH{1}.Period = 20;
cfg.PDSCH{2}.SlotAllocation = 3:4;                                % 15 kHz slots 3..4 = 3..5 ms
```

### Sizing and placing carriers by hand (seeded / manual builds)

When you add a lower-SCS carrier yourself, don't invent RB counts or offsets.
Two rules make every value legal and reproducible:

**1. Look up `NSizeGrid` per numerology from the bandwidth table.** The maximum
RB count for each SCS at a given channel bandwidth is tabulated in TS 38.101-1
Table 5.3.2-1 (FR1) and TS 38.101-2 Table 5.3.2-1 (FR2). Use the table value
instead of guessing. `nrDLCarrierConfig.FR1BandwidthTable` exists only from
R2026a, so on R2024b–R2025b write the values in:

```matlab
% TS 38.101-1 Table 5.3.2-1, 40 MHz
n15 = 216;   % 15 kHz
n30 = 106;   % 30 kHz
```

A 30 kHz carrier at 40 MHz is 106 RB, not 108 (half of 216). The table maximum
leaves room for the minimum guard band at each edge, and the guard band at
30 kHz is wider than at 15 kHz.

**2. Center each lower-SCS carrier on the highest-SCS carrier's Point A.** The
generator fixes Point A on the highest-SCS carrier, so every other carrier's
`NStartGrid` follows from it. This four-step rule gives the exact offsets the
constructor would (and explains why the R2026b constructor puts the 30 kHz
carrier at `NStartGrid = 1` in a 40 MHz layout):

1. **Point A → center**, in the highest carrier's RBs:
   `pointA = NSizeGrid_high/2 + NStartGrid_high`.
2. **Ideal start** of a lower carrier (`ratio = SCS_high / SCS_low`):
   `NStartGrid_low = pointA*ratio − NSizeGrid_low/2`.
3. **If that start is negative**, the low carrier can't fit around the current
   Point A — shift the *high* carrier right by `ceil(|NStartGrid_low|/ratio)`,
   recompute `pointA`, and redo step 2. (This is what nudges the 30 kHz carrier
   to `NStartGrid = 1`.)
4. **If the start is non-integer**, the carrier would straddle a guard band —
   round it up (`ceil`) and drop one RB (`NSizeGrid_low − 1`).

Set each BWP's `NStartBWP`/`NSizeBWP` to match its carrier (or a sub-range of
it, for an FDD split).

## Seeded scalar constructor (R2026a): highest SCS in the constructor

Below R2026b there is no SCS-list form, but you can still let the scalar
constructor place the hardest carrier. **Seed it with the highest SCS**, then
add the lower-SCS carrier and BWP manually around it. The example is for 15 and
30 kHz and uses the **preferred FDD** separation. Its comments give the 40 MHz
numbers. For another bandwidth up to 50 MHz (the widest 15 kHz entry in the
table), change the two `40` values. If the halved 30 kHz BWP is too small
for the CORESET (below about 40 MHz), add the CORESET fit snippet from
`critical-rules.md` ("CORESET Must Fit Within BWP") before
generating. At 5 MHz the 30 kHz half (5 RB) holds no CORESET, and the snippet
stops: set `cfg.PDCCH{1}.Enable = false` there. For another SCS pair, adapt the
values and re-run: the SSB on the lower-SCS carrier can then clash with the PDCCH
(`(PDCCH{1}, SSBurst)`), so move one of them in time or frequency.

BWP 1 here starts mid-carrier, so the constructor's `CSIRS{1}` (from RB 0) misses
it or covers only part of it, without an error. For a CSI-RS on BWP 1, add after
the block `cfg.CSIRS{1}.Enable = true`,
`cfg.CSIRS{1}.RBOffset = cfg.BandwidthParts{1}.NStartBWP - cfg.SCSCarriers{1}.NStartGrid`
and `cfg.CSIRS{1}.NumRB = cfg.BandwidthParts{1}.NSizeBWP`, then count its REs as
in "CSI-RS Must Not Conflict With Other Channels" in `critical-rules.md`.

```matlab
cfg = nrDLCarrierConfig('FR1', 40, 30);   % highest SCS -> stays Point-A centered

% Size the 15 kHz carrier from the bandwidth table and place it with the
% centering rule (see "Sizing and placing carriers by hand").
n15   = nrDLCarrierConfig.FR1BandwidthTable{"15kHz","40MHz"};   % 216 RB
c30   = cfg.SCSCarriers{1};                                     % 30 kHz, NStartGrid=0, 106 RB
ratio = 30/15;

% Center 15 kHz on the 30 kHz carrier's Point A.
pointA   = c30.NSizeGrid/2 + c30.NStartGrid;
nStart15 = pointA*ratio - n15/2;                 % ideal start: -2 (does not fit)

% Step 3: negative start -> shift the 30 kHz carrier right, then recompute.
NStartGrid30 = c30.NStartGrid;
if nStart15 < 0
    NStartGrid30 = max(NStartGrid30, ceil(abs(nStart15)/ratio));   % -> 1
    pointA   = c30.NSizeGrid/2 + NStartGrid30;
    nStart15 = pointA*ratio - n15/2;                               % -> 0
end
% Step 4: non-integer start -> round up and drop an RB (not needed here).
nSize15 = n15;
if floor(nStart15) ~= nStart15
    nStart15 = ceil(nStart15);
    nSize15  = nSize15 - 1;
end
cfg.SCSCarriers{1}.NStartGrid = NStartGrid30;    % apply the shift

% Reuse a 15 kHz carrier that the constructor already added (5 MHz), because
% only one carrier per SCS is allowed.
k15 = find(cellfun(@(c) c.SubcarrierSpacing == 15, cfg.SCSCarriers));
if isempty(k15)
    cfg.SCSCarriers{end+1} = nrSCSCarrierConfig;   % SubcarrierSpacing defaults to 15
    k15 = numel(cfg.SCSCarriers);
end
cfg.SCSCarriers{k15}.NStartGrid = nStart15;
cfg.SCSCarriers{k15}.NSizeGrid  = nSize15;
scs15 = cfg.SCSCarriers{k15};

% Matching 15 kHz BWP, sized to the lower half of the band (FDD).
bwp15 = nrWavegenBWPConfig;   % SubcarrierSpacing defaults to 15
bwp15.BandwidthPartID   = 2;
bwp15.NStartBWP = scs15.NStartGrid;
bwp15.NSizeBWP  = floor(scs15.NSizeGrid/2);
cfg.BandwidthParts{end+1} = bwp15;

% Shrink the 30 kHz BWP to the upper half (FDD). It starts at the end of the
% 15 kHz half, in 30 kHz RBs rounded up, so the halves cannot overlap.
c30 = cfg.SCSCarriers{1};   % re-read: NStartGrid now reflects the shift
cfg.BandwidthParts{1}.NStartBWP = ceil((bwp15.NStartBWP + bwp15.NSizeBWP) / ratio);   % 54
cfg.BandwidthParts{1}.NSizeBWP  = (c30.NStartGrid + c30.NSizeGrid) - cfg.BandwidthParts{1}.NStartBWP;

% PDSCH per BWP. FDD sub-bands don't overlap, so both run every slot — the
% default SlotAllocation (0:9) already does this and needn't be restated.
cfg.PDSCH{2} = cfg.PDSCH{1};
cfg.PDSCH{2}.Label = 'PDSCH2';
cfg.PDSCH{2}.RNTI = 2;
cfg.PDSCH{1}.PRBSet = 0:cfg.BandwidthParts{1}.NSizeBWP-1;
cfg.PDSCH{2}.BandwidthPartID = 2;
cfg.PDSCH{2}.PRBSet = 0:bwp15.NSizeBWP-1;
% PDCCH stays enabled on BWP1 (its default); PDSCH{1} rate-matches around it.

[waveform, info] = nrWaveformGenerator(cfg);
```

---

## Fallback build (R2024b–R2025b): fully manual dual-carrier build

When calculating offsets, remember that `NStartGrid` for the 30 kHz carrier
is in units of 30 kHz RBs. Two 15 kHz RBs occupy the same bandwidth as one
30 kHz RB.

SCS carriers can overlap in frequency (both `NStartGrid = 0`) or be separated
with `NStartGrid` offsets. The example below uses an offset layout and sizes the
BWPs so they occupy different frequency bands — i.e. the **preferred FDD**
separation. Its carriers are small (52 RB and 38 RB) and leave part of the
channel unused. For full-width carriers, size and place them with the rules in
"Sizing and placing carriers by hand" (216 RB at 15 kHz from `NStartGrid = 0`,
106 RB at 30 kHz from `NStartGrid = 1`).

### Example: 40 MHz, Two BWPs (15 kHz + 30 kHz), FDD

```matlab
% Set only the properties this layout requires; FrequencyRange (FR1),
% NCellID (1), NumSubframes (10), NStartGrid/NStartBWP (0), and CORESET
% Duration (2) are left at their defaults rather than restated.
cfg = nrDLCarrierConfig;
cfg.ChannelBandwidth = 40;

% SCS Carrier 1: 15 kHz, lower part of the channel (SubcarrierSpacing defaults to 15,
% NStartGrid to 0 — neither is restated)
scsC1 = nrSCSCarrierConfig;
scsC1.NSizeGrid = 52;     % 52 of the 216 RB that 40 MHz allows at 15 kHz

% SCS Carrier 2: 30 kHz, above carrier 1
scsC2 = nrSCSCarrierConfig;
scsC2.SubcarrierSpacing = 30;
scsC2.NStartGrid = 28;    % 28 x 30 kHz RB = 56 x 15 kHz RB, past carrier 1's 52 RB
scsC2.NSizeGrid = 38;

cfg.SCSCarriers = {scsC1, scsC2};

% BWP 1: uses 15 kHz SCS carrier (BandwidthPartID defaults to 1,
% SubcarrierSpacing to 15, NStartBWP to 0 — none is restated)
bwp1 = nrWavegenBWPConfig;
bwp1.NSizeBWP = 48;       % Fits within 52-RB carrier

% BWP 2: uses 30 kHz SCS carrier
bwp2 = nrWavegenBWPConfig;
bwp2.BandwidthPartID = 2;
bwp2.SubcarrierSpacing = 30;
bwp2.NStartBWP = 28;      % Matches carrier NStartGrid
bwp2.NSizeBWP = 34;       % Fits within 38-RB carrier

cfg.BandwidthParts = {bwp1, bwp2};

% CORESET on BWP 1 only. The default 48-RB CORESET (8 x 6 RB, Duration 2)
% fits the 48-RB BWP. A smaller CORESET has too few CCEs for the default
% aggregation-level-16 candidate and errors before R2026a.
% PDCCH{1}.BandwidthPartID defaults to 1 (BWP 1) — no need to set it

% PDSCH 1: BWP 1, starts after CORESET symbols. The two BWPs occupy different
% frequency bands, so no time separation is needed — SlotAllocation stays at
% its every-slot default on both.
pdsch1 = nrWavegenPDSCHConfig;   % BandwidthPartID defaults to 1 (BWP 1)
pdsch1.SymbolAllocation = [2 12];  % After 2-symbol CORESET
pdsch1.PRBSet = 0:47;

% PDSCH 2: BWP 2, full slot. A PDSCH on another BWP models a second UE.
pdsch2 = nrWavegenPDSCHConfig;
pdsch2.Label = 'PDSCH2';   % a new PDSCH is also labelled 'PDSCH1'
pdsch2.RNTI = 2;
pdsch2.BandwidthPartID = 2;
pdsch2.SymbolAllocation = [0 14];
pdsch2.PRBSet = 0:33;

cfg.PDSCH = {pdsch1, pdsch2};

% SSBurst on BWP 1 (15 kHz carrier has 52 RBs >= 20). Case A is the 15 kHz
% SSB pattern and is already the BlockPattern default — no need to set it.

[waveform, info] = nrWaveformGenerator(cfg);
```

----

Copyright 2026 The MathWorks, Inc.

----

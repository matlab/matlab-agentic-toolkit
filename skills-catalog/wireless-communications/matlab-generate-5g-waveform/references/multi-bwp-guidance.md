# Multi-BWP Waveform Generation

## Key Constraints

1. **Each BWP needs an SCS carrier at its subcarrier spacing.** BWPs with the same SCS can share one carrier
2. **Each BWP must fit within its SCS carrier** (see [BWP Must Fit Within SCS Carrier](critical-rules.md#bwp-must-fit-within-scs-carrier))
3. **Channels in different BWPs must not overlap** in time-frequency resources
4. **BWP IDs must be unique** across all bandwidth parts
5. **CORESET is only needed in the BWP that carries PDCCH**

## Separating the two BWPs: FDD (preferred), TDD, Hybrid

Two BWPs on co-located carriers share the same physical spectrum, so their
channels will conflict unless you separate them. There are three ways to do it.
**Prefer FDD** — it is the simplest to reason about and the most realistic.

| Strategy | How BWPs are separated | Channels can run… | When to use |
|----------|------------------------|-------------------|-------------|
| **FDD** *(preferred)* | In **frequency**: each BWP occupies a different sub-band (offset `NStartBWP`, reduced `NSizeBWP`). Carriers stay where the constructor put them. | in **every slot** — no time coordination | Default. Simplest and most realistic. |
| **TDD** | In **time**: both BWPs stay full-band (overlap in frequency) and are scheduled in disjoint slots. | only in disjoint slots | You specifically need each BWP to span the full channel. |
| **Hybrid** | In **both**: BWPs partially overlap in frequency; the overlap is resolved by scheduling in disjoint slots. | full-band only where they don't overlap in time | Wider BWPs than FDD allows, without full TDD time-sharing. |

**Why FDD is simplest:** the constructor already produced legal carrier
`NStartGrid`/`NSizeGrid` values, so subdividing the band into two BWPs is a
bounded adjustment within numbers that were already validated — you are not
solving the Point-A centering constraint yourself. And because the sub-bands
don't overlap, you never have to reason about slot durations across
numerologies.

**FDD sizing math.** A BWP's physical position runs from `NStartBWP` to
`NStartBWP + NSizeBWP`, measured in **that carrier's RBs**. A 15 kHz RB is
**half** the width of a 30 kHz RB, so `108` 15-kHz RBs cover the same bandwidth
as `54` 30-kHz RBs. To split a band at its midpoint: give the 15 kHz BWP the
lower half and the 30 kHz BWP the upper half starting at the matching offset.
Containment must still hold in each carrier's own SCS units:
`NStartGrid_carrier ≤ NStartBWP` and
`NStartBWP + NSizeBWP ≤ NStartGrid_carrier + NSizeGrid`.

> **Mind the 30 kHz carrier's `NStartGrid`.** On R2026b the constructor sets the
> 30 kHz carrier to `NStartGrid = 1`, not 0. That offset centers the narrower
> 30 kHz carrier (106 RB = 38.16 MHz) on the same Point A as the wider 15 kHz
> carrier (216 RB = 38.88 MHz): the 0.72 MHz (2 RB) width difference is split as
> one RB of guard on each side. Because BWP offsets are measured in the
> carrier's own grid, the 30 kHz BWP must satisfy `NStartBWP ≥ 1` and end at
> `≤ NStartGrid + NSizeGrid = 107`. Read the carrier's real values rather than
> assuming a zero origin.

**TDD/Hybrid time separation:** reckon overlap in **absolute time, not slot
indices**. A 30 kHz slot is half the duration of a 15 kHz slot, so
`SlotAllocation = 0:2` on a 15 kHz BWP (0–3 ms) and `6:9` on a 30 kHz BWP
(3–5 ms) are disjoint even though the raw index ranges look like they overlap.
`Period` is also counted in the BWP's own slots. The default `Period` of 10 slots
is 10 ms at 15 kHz but 5 ms at 30 kHz, so a 30 kHz channel left at the default
repeats in the second half of the frame, and a `SlotAllocation` of 10 or more
gives no PDSCH at all. For one allocation per 10 ms frame, set `Period` to the
BWP's slots in 10 ms, `10*SCS/15`: 10, 20, 40 or 80 at 15, 30, 60 or 120 kHz. Set
it on every channel you confine with `SlotAllocation` (the PDCCH and both PDSCHs),
each at its own BWP's SCS, and use it as the first `CSIRSPeriod` value of a CSI-RS. The TDD and Hybrid blocks below leave `PDSCH{1}` at the
default because their BWP 1 is 15 kHz. With another lowest SCS (for example
`[30 60]`), set it there too.

## Build approach

On R2026b and later, build both carriers and both BWPs with the SCS-list
constructor below. On R2026a the SCS list errors (`Arrays have incompatible
sizes for this operation`). On an older release, use
[multi-bwp-pre-r2026b.md](multi-bwp-pre-r2026b.md) (seeded scalar
constructor on R2026a, fully manual build on R2024b–R2025b), which also has the
Point A centering rule for sizing carriers by hand.

## Preferred build (R2026b+): SCS-list constructor

Pass a vector of subcarrier spacings and the constructor builds a legal,
channel-filling dual-numerology layout — both SCS carriers and both BWPs, each
sized to the standard maximum for the channel. On R2026b, a 40 MHz FR1 channel
yields:

```
C1: 15 kHz, NStartGrid=0, NSizeGrid=216   ([0.00, 38.88] MHz)
C2: 30 kHz, NStartGrid=1, NSizeGrid=106   ([0.36, 38.52] MHz, centered on Point A)
BWP1 / BWP2 initially fill their carriers (216 / 106 RB).
```

### FDD (preferred): separate the BWPs in frequency

Shrink each BWP and offset the 30 kHz BWP so the two occupy adjacent sub-bands.
The carriers stay exactly where the constructor placed them.

```matlab
cfg = nrDLCarrierConfig("FR1", 40, [15 30]);   % two numerologies in one call

% Split the band at its midpoint (19.44 MHz). 108 15-kHz RBs == 54 30-kHz RBs.
% BWP1 (15 kHz): lower half. NStartBWP stays at its default 0, so only resize.
cfg.BandwidthParts{1}.NSizeBWP = 108;                                          % -> [0.00, 19.44] MHz
% BWP2 (30 kHz): upper half. Its carrier starts at NStartGrid=1, so offsets are
% in that grid: index 54 == 19.44 MHz; fill to the carrier end (grid 107).
cfg.BandwidthParts{2}.NStartBWP = 54;   cfg.BandwidthParts{2}.NSizeBWP = 53;   % -> [19.44, 38.52] MHz

% One PDSCH per BWP, each full-BWP. The sub-bands don't overlap in frequency,
% so no time coordination is needed — SlotAllocation stays at its default
% (every slot, 0:9), which needn't be restated.
cfg.PDSCH{2} = cfg.PDSCH{1};
cfg.PDSCH{2}.Label = 'PDSCH2';   % the copy keeps 'PDSCH1'; rename to tell them apart
cfg.PDSCH{2}.RNTI = 2;          % a PDSCH on another BWP models a second UE
cfg.PDSCH{1}.PRBSet = 0:cfg.BandwidthParts{1}.NSizeBWP-1;
cfg.PDSCH{2}.BandwidthPartID = 2;
cfg.PDSCH{2}.PRBSet = 0:cfg.BandwidthParts{2}.NSizeBWP-1;

% The constructor enables PDCCH on BWP1 by default; left as-is, its CORESET
% sits in BWP1's sub-band and PDSCH{1} rate-matches around it. At 40 MHz it
% fits BWP1's 108 RB. A BWP1 under 48 RB does not hold it (below 20 MHz at
% [15 30], below 40 MHz at [30 60], 50 MHz at FR2 [60 120]), nor one under
% 53 RB that starts off a 6-RB boundary: trim it with the CORESET fit snippet
% in critical-rules.md.

[waveform, info] = nrWaveformGenerator(cfg);
```

### TDD variant: full-band BWPs, separate in time

Keep both BWPs at their full constructor size (they overlap in frequency) and
schedule the two PDSCHs in disjoint slots instead.

```matlab
cfg = nrDLCarrierConfig("FR1", 40, [15 30]);   % BWPs keep full size (216 / 106 RB)

% The default PDCCH repeats every slot (Period=1), so with full-band BWPs it
% would collide with BWP2's PDSCH. Confine it to BWP1's active window instead
% of disabling it.
cfg.PDCCH{1}.SlotAllocation = 0:2;
cfg.PDCCH{1}.Period = 10;            % once per 10 ms at 15 kHz, never in BWP2's slots

cfg.PDSCH{2} = cfg.PDSCH{1};
cfg.PDSCH{2}.Label = 'PDSCH2';
cfg.PDSCH{2}.RNTI = 2;
cfg.PDSCH{1}.PRBSet = 0:cfg.BandwidthParts{1}.NSizeBWP-1;
cfg.PDSCH{1}.SlotAllocation = 0:2;   % 15 kHz slots 0..2 = 0..3 ms
cfg.PDSCH{2}.BandwidthPartID = 2;
cfg.PDSCH{2}.PRBSet = 0:cfg.BandwidthParts{2}.NSizeBWP-1;
cfg.PDSCH{2}.SlotAllocation = 6:9;   % 30 kHz slots 6..9 = 3..5 ms
cfg.PDSCH{2}.Period = 20;            % 20 x 30 kHz slots = 10 ms, so no repeat at 8..10 ms

% A CSI-RS on BWP1 spans BWP2's band too, so keep it in BWP1's window
% (first value 10*SCS/15 at BWP1's SCS, 10 here):
% cfg.CSIRS{1}.Enable = true; cfg.CSIRS{1}.CSIRSPeriod = [10 1];

[waveform, info] = nrWaveformGenerator(cfg);
```

### Hybrid variant: partial frequency overlap, resolved in time

Give each BWP more bandwidth than a clean FDD split allows; where they overlap
in frequency, keep the PDSCHs in disjoint slots.

```matlab
cfg = nrDLCarrierConfig("FR1", 40, [15 30]);
cfg.BandwidthParts{1}.NSizeBWP = 140;                                          % 15 kHz -> [0.00, 25.20] MHz (NStartBWP stays 0)
cfg.BandwidthParts{2}.NStartBWP = 40;   cfg.BandwidthParts{2}.NSizeBWP = 66;   % 30 kHz -> [14.40, 38.16] MHz
% Bands overlap over 14.40–25.20 MHz, so the two PDSCHs must not share slots.

% Keep the default PDCCH out of BWP2's slots (see the TDD note on Period).
cfg.PDCCH{1}.SlotAllocation = 0:2;
cfg.PDCCH{1}.Period = 10;

cfg.PDSCH{2} = cfg.PDSCH{1};
cfg.PDSCH{2}.Label = 'PDSCH2';
cfg.PDSCH{2}.RNTI = 2;
cfg.PDSCH{1}.PRBSet = 0:cfg.BandwidthParts{1}.NSizeBWP-1;
cfg.PDSCH{1}.SlotAllocation = 0:2;
cfg.PDSCH{2}.BandwidthPartID = 2;
cfg.PDSCH{2}.PRBSet = 0:cfg.BandwidthParts{2}.NSizeBWP-1;
cfg.PDSCH{2}.SlotAllocation = 6:9;
cfg.PDSCH{2}.Period = 20;            % one allocation per 10 ms frame at 30 kHz

[waveform, info] = nrWaveformGenerator(cfg);
```

## Plotting Multiple BWP Resource Grids

```matlab
figure;
tiledlayout(numel(info.ResourceGrids), 1);
for k = 1:numel(info.ResourceGrids)   % one grid per BWP, in cfg.BandwidthParts order
    nexttile;
    imagesc(abs(info.ResourceGrids(k).ResourceGridBWP(:,:,1)));
    axis xy;
    xlabel('OFDM Symbols');
    ylabel('Subcarriers');
    title("BWP " + k + " — " + cfg.BandwidthParts{k}.SubcarrierSpacing + " kHz SCS");
    colorbar;
end
```

## Avoiding Channel Conflicts

If `nrWaveformGenerator` reports conflicting channels (e.g., "PDCCH{1} and
PDSCH{2} are in conflict"), separate them. **Prefer frequency separation** — it
lets every channel run in every slot:

- **Frequency (preferred):** Use `PRBSet`, or size BWPs into non-overlapping
  sub-bands (FDD), so channels never share physical spectrum.
- **Time:** Use `SlotAllocation` to schedule channels in different slots (TDD).
- **Both (Hybrid):** Where bands must partially overlap, resolve just the
  overlap in time.
- **BWP:** Assign channels to different BWPs (which use different SCS carriers) —
  but see the caveat below.

Remember: channels in different BWPs at different numerologies can still
conflict if their physical frequency ranges overlap. Two full-band PDSCHs on
co-located carriers **will** conflict unless separated in time or frequency.

**When separating in time, reckon in absolute time, not slot indices.** A 30 kHz
slot is half the duration of a 15 kHz slot, so `SlotAllocation = 0:2` on a
15 kHz BWP (0–3 ms) and `SlotAllocation = 6:9` on a 30 kHz BWP (3–5 ms) are
disjoint, even though the raw index ranges look like they might not be.
`Period` counts the BWP's own slots too, so set it to `10*SCS/15` (20 at 30 kHz)
for one allocation per 10 ms.

----

Copyright 2026 The MathWorks, Inc.

----

# PRACH

Values verified on R2026b, R2026a and R2025a. `nrWaveformGenerator` has no PRACH,
and `nrWavegenPRACHConfig` does not exist.

## Setup

`carrier` is an `nrCarrierConfig` with the UL carrier's SCS and `NSizeGrid`, and
`prach` an `nrPRACHConfig`. `FrequencyRange` (`'FR1'`) and `DuplexMode` (`'FDD'`)
are defaults. Set `DuplexMode = 'TDD'` for unpaired FR1 bands and always in FR2,
because FR2 PRACH has only the unpaired table. The default
`ConfigurationIndex` 27 and `SubcarrierSpacing` 1.25 kHz are a long preamble
(format 0), so set both for a short format:

```matlab
carrier = nrCarrierConfig(SubcarrierSpacing=30, NSizeGrid=51);    % 20 MHz, 30 kHz UL carrier
prach   = nrPRACHConfig(ConfigurationIndex=104, SubcarrierSpacing=30);   % format A1, FDD
```

The PRACH SCS must suit the format: 1.25 kHz for formats 0 to 2, 5 kHz for
format 3, and for the short formats (A1 to C2) 15 or 30 kHz in FR1, or 60, 120,
480 or 960 kHz in FR2.

## Slot Loop

The loop is a local function at the end of the task script, so its variables
stay out of the script's workspace. It places **PRACH slots** back to back from
the start of SFN 0, not carrier slots. `nrPRACHOFDMModulate` returns one PRACH
slot per call. For short formats it is always the same length (0.5 ms at 30 kHz
PRACH, 1 ms at 15 kHz), and for FDD formats 0 and 3 it is 1 ms. For TDD formats 0
and 3 it can be 0, 1 or 2 ms. For formats 1 and 2 it varies (0 to 7 ms), and a slot can start up to 3 ms before its preamble,
so each slot starts where the previous one ends. The last slot is cut at the end
of the waveform. Pass the UL waveform length (`NumSubframes`) as `lenMs`, so that
`waveform = ulWaveform + prachWave`. The first lines take the allowed
`ActivePRACHSlot` values from the configuration table (TS 38.211 5.3.2): 0 for
1.25, 5, 15 and 60 kHz PRACH. Otherwise, with `r = SCS/15` (FR1) or `SCS/60`
(FR2) PRACH slots per reference slot, `r-1`, or `r/2-1` and `r-1` when the table
lists 2 PRACH slots:

The block holds a local function, so save it in a script file and run the script
by name. It does not run as inline code.

```matlab
[prachWave, nOcc] = prachWaveform(carrier, prach, 0, 10);   % startMs = 10*SFN, lenMs = NumSubframes
assert(any(prachWave), "No PRACH in this waveform. Check ConfigurationIndex " + ...
    "and SubcarrierSpacing, or set startMs to a frame that has occasions.")

% Local functions go at the end of the task script.
function [prachWave, nOcc] = prachWaveform(carrier, prach, startMs, lenMs)
% PRACH from startMs to startMs + lenMs (ms from the start of SFN 0) at the
% carrier's sample rate, and the number of preambles that start in it.
if prach.FrequencyRange == "FR2"
    T = prach.Tables.ConfigurationsFR2;          r = prach.SubcarrierSpacing/60; ns = "PRACHSlotsPer60kHzSlot";
elseif prach.DuplexMode == "TDD"
    T = prach.Tables.ConfigurationsFR1Unpaired;  r = prach.SubcarrierSpacing/15; ns = "PRACHSlotsPerSubframe";
else
    T = prach.Tables.ConfigurationsFR1PairedSUL; r = prach.SubcarrierSpacing/15; ns = "PRACHSlotsPerSubframe";
end
nps = T.(ns)(T.ConfigurationIndex == prach.ConfigurationIndex);   % 1 or 2 (NaN for long formats)
if r <= 1, aps = 0; elseif nps == 2, aps = [r/2-1, r-1]; else, aps = r-1; end

ofdm      = nrOFDMInfo(carrier);
first     = startMs * ofdm.SampleRate / 1e3;          % samples before the waveform
waveLen   = first + lenMs * ofdm.SampleRate / 1e3;    % samples from SFN 0 to the waveform end
prachWave = zeros(waveLen, 1); nOcc = 0; offset = 0; n = 0;
while offset < waveLen                                % PRACH slots, back to back
    prach.NPRACHSlot = n;
    slotWave = [];
    for a = aps                                       % the allowed ActivePRACHSlot values
        prach.ActivePRACHSlot = a;
        for ti = 0:prach.NumTimeOccasions-1
            prach.TimeIndex = ti;
            ind  = nrPRACHIndices(carrier, prach);
            grid = nrPRACHGrid(carrier, prach);
            grid(ind) = nrPRACH(carrier, prach);
            w = nrPRACHOFDMModulate(carrier, prach, grid);   % this PRACH slot, also when empty
            if isempty(slotWave), slotWave = w; else, slotWave = slotWave + w; end
            s0 = offset + find(w, 1);                 % first sample of this preamble
            nOcc = nOcc + (~isempty(s0) && s0 > first && s0 <= waveLen);
        end
    end
    k = offset + (1:numel(slotWave)); keep = k <= waveLen;   % cut at the waveform end
    prachWave(k(keep)) = prachWave(k(keep)) + slotWave(keep);
    offset = offset + numel(slotWave); n = n + 1;
end
prachWave = prachWave(first+1:end);                   % the lenMs of the waveform
end
```

For the setup above, the function finds 36 preambles in 10 ms. A disallowed
`ActivePRACHSlot` assigns without error, but every PRACH function then errors, so
use only the values from the rule. Empty PRACH slots are still
modulated, because their length moves the next slot. `nOcc` counts the preambles
that start in the waveform, by their first sample, so a preamble whose PRACH slot
starts in the previous frame is counted in this one. A preamble that starts near
the end is cut there (a format 1 preamble at subframe 9 runs past 10 ms). The
waveform can also begin with the tail of the previous frame's preamble, which is
not counted. So for FDD format 1 configurations 31, 35, 39 and 43 some frames
give `nOcc` 0 with PRACH samples, and the check tests the samples, not `nOcc`.
A window that does not start on a frame boundary can count one preamble more or
less at its edges. The loop generates every PRACH slot from SFN 0, so a late frame
takes long (about a minute for 10 ms at SFN 100).

`nrPRACHIndices` ignores `carrier.NFrame`. The frame is part of `NPRACHSlot`, which
counts from SFN 0. A configuration with SFN period `x` greater than 1 has occasions
only in frames with `mod(SFN, x) == y` (`prach.Tables` for your duplex mode and
frequency range, columns `x` and `y`). Configuration 0 (format 0, `x` = 16, `y` = 1)
has none in SFN 0, so set `startMs = 10` for SFN 1. `nrPRACHOFDMModulate` has no
`SampleRate` option. It uses the carrier's sample rate.

## PRACH RBs

Keep the PUSCH `PRBSet` clear of the PRACH RBs,
`RBOffset + FrequencyStart + FrequencyIndex*nRB + (0:nRB-1)`. With FDM'd occasions
(`FrequencyIndex` 0 to M-1), clear `RBOffset + FrequencyStart + (0:M*nRB-1)`. These
are RBs of the carrier grid. `PRBSet` counts from the BWP start, so subtract
`NStartBWP - NStartGrid` when the BWP does not start at the carrier start.
`nrPRACHConfig` has no RB-count property:

```matlab
scsTable = prach.Tables.SupportedSCSCombinations;   % TS 38.211 Table 6.3.3.2-1
nRB = scsTable.NRBAllocation(scsTable.LRA == prach.LRA & ...
    scsTable.PRACHSubcarrierSpacing == prach.SubcarrierSpacing & ...
    scsTable.PUSCHSubcarrierSpacing == carrier.SubcarrierSpacing);
```

## Example Helper

For a single PRACH configuration without PUSCH,
`5g/NewRadioPRACHWaveformGenerationExample` (R2024b+) provides
`hNRPRACHWaveformGenerator`. Copy it with `copyExampleHelpers` as in the Shipped Examples section of SKILL.md. One call fills
one occasion per PRACH slot, and it generates only
`floor(NumSubframes/SubframesPerPRACHSlot)` PRACH slots, so for formats 1 and 2
it can miss the last occasion, and its output can be longer than `NumSubframes`. Use `prachWaveform` to cover every occasion or to
add PUSCH.

----

Copyright 2026 The MathWorks, Inc.

----

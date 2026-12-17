# NR Sidelink

Example `5g/NRSidelinkVectorWaveformGenerationExample` (R2024b+). The helpers come from `copyExampleHelpers` (Shipped Examples in SKILL.md). Do not set up the example yourself. Values verified on R2026b and R2025a.

5G Toolbox has no sidelink waveform function (`nrSidelinkConfig` and
`nrSLWaveformGenerator` do not exist). The example builds the waveform in a
slot loop. The task script is an edited copy of the example script (setup in
the Shipped Examples section of SKILL.md). Edit the parameter lines at the top:

| Line in the script | What it sets |
|--------------------|--------------|
| `rmc   = "R.PSSCH.2-1.2";` | Starting RMC (TS 38.101-4 A.6). The comments above it list `R.PSSCH.2-1.1` to `R.PSSCH.2-1.5` with PRBs, modulation and code rate |
| `bwscs = [20 30];` | Bandwidth (MHz) and SCS (kHz). Rel-16 sidelink: 10, 20, 30, 40 MHz, and the RMCs are defined at 20 MHz / 30 kHz. The resource pool also accepts 5 MHz. At 5 MHz / 30 kHz the band holds one subchannel, so `R.PSSCH.2-1.3` to `2-1.5` generate and `2-1.1` and `2-1.2` error on an unrecognized `MaxNumSubchannel`, which means the band is too narrow. Say when a request is outside these |
| `waveconfig.Pool.sl_*` | Resource pool, PSFCH period (`sl_PSFCH_Period_r16`), and on R2026b+ the S-SSB schedule (`sl_NumSSB_WithinPeriod_r16`, ...) |
| `waveconfig.NumSlots`, `NHARQProcesses`, `RVSequence` | PSSCH slots, HARQ processes, RV sequence |

Match the spacing with a pattern, and check that the edit changed the code (a
pattern that does not match changes nothing and generates the default RMC):

```matlab
code = readExampleScript("NRSidelinkVectorWaveformGenerationExample");
new  = regexprep(code, 'rmc\s*=\s*"[^"]*";', 'rmc = "R.PSSCH.2-1.3";', 'once');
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
The example code assigns many variables (`waveconfig`, `pool`,
`sltransmission` and others), so add your own lines after it without reusing
those names.

The script's outputs are `waveform`, `resourcegrid`, `sltransmission` and `pool`.
The sample rate is `nrOFDMInfo(pool.SCSCarrier).SampleRate`.

- Pick the RMC that matches the request and keep its code rate
  (`sltransmission.TargetCodeRate`). Do not choose your own MCS.
- Check the RMC defaults before editing: the RMCs already set a PSFCH period of
  4 and the script already sets 4 HARQ processes. On R2026b+ it also sets an
  S-SSB schedule.
- `NumSlots` counts PSSCH slots. On R2026b+ the S-SSB-only slots come on top, so
  the default `NumSlots = 20` at 30 kHz gives 11 ms, not 10 ms (the script's
  comment "20 slots = 1ms" is also wrong). Check the length with
  `numel(waveform)/sr`. Without S-SSB (`sl_NumSSB_WithinPeriod_r16 = 0`) it is
  10 ms.
- S-SSB and PSFCH transmission need R2026b+. Before R2026b the resource pool
  has no S-SSB properties, and `sl_PSFCH_Period_r16` only reserves the PSFCH
  symbols. If the task needs S-SSB or PSFCH on an earlier release, say so.
- On R2026b+, with an RV sequence such as `[0 2 3 1]`, a warning that a
  retransmission's transport block size changed is expected. PSFCH slots carry
  fewer PSSCH resource elements.

----

Copyright 2026 The MathWorks, Inc.

----

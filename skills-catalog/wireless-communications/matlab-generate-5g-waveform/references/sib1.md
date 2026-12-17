# SIB1 (Initial Access: SS Burst, CORESET 0, SIB1)

Example `5g/NRCellSearchMIBAndSIB1RecoveryExample`, R2024b+.
`hSIB1WaveformConfiguration` returns an `nrDLCarrierConfig` with the SS burst
(MIB) and CORESET 0, and per SS block a Type0-PDCCH search space, an SI-RNTI
PDCCH and a SIB1 PDSCH, with the DCI format 1_0 bits that point each PDCCH to
its PDSCH. The helpers come from `copyExampleHelpers` (Shipped Examples in
SKILL.md). Do not set up the example yourself. Values verified on R2026b: the
example's receiver decodes SIB1 from these waveforms.

```matlab
c = struct();
c.NCellID = 102;
c.BlockPattern = "Case B";                 % FR1: Case A, B, C. FR2: Case D, E
c.TransmittedBlocks = [1 1 1 1 0 0 0 0];   % one entry per SS block (4, 8 or 64)
c.SubcarrierSpacingCommon = 15;            % MIB subCarrierSpacingCommon, kHz
c.MinChannelBW = 5;                        % band minimum channel bandwidth, MHz (FR1: 5, 10 or 40)
c.PDCCHConfigSIB1 = 4;                     % MIB pdcch-ConfigSIB1 (4 MSB CORESET 0, 4 LSB search space)
c.DMRSTypeAPosition = 2;                   % the helper's default is 3
c.EnableSIB1 = 1;
cfg = hSIB1WaveformConfiguration(c);
[waveform, info] = nrWaveformGenerator(cfg);
sampleRate = info.ResourceGrids(1).Info.SampleRate;
```

- **Do not build SIB1 by hand.** The UE finds SIB1 only when CORESET 0, the
  search space slots, the PDCCH (RNTI 65535, `DMRSScramblingID` empty), the DCI
  bits and the PDSCH all agree. Hand-built versions miss this, and the waveform
  still generates without error. Do not change these objects in `cfg`, and do
  not set the PDCCH `DataSource` to random bits.
- **DCI and PDSCH**: set them through `c.DCI`, a struct with any of
  `FrequencyDomainResources` (the RIV over the CORESET 0 size),
  `TimeDomainResources` (row of the default time-domain table minus 1, table A
  for multiplexing pattern 1), `ModulationCoding` (0 to 9, QPSK) and
  `RedundancyVersion`. The default is 8 PRB from PRB 0,
  row 1, MCS 0. The helper builds the DCI bits and the PDSCH from the same
  values. The RIV for `L` PRB from `start` in `N` PRB is `N*(L-1)+start` when
  `L-1 <= floor(N/2)`, otherwise `N*(N-L+1)+(N-1-start)` (TS 38.214 5.1.2.2.2).
- **Power**: `c.Power` (dB, one value per SS block) applies to the SS block and
  to its SIB1 PDCCH and PDSCH.
- **kSSB**: the helper has no field. After the call, set
  `cfg.SSBurst.NCRBSSB` first, then `cfg.SSBurst.KSSB`. `KSSB` is ignored while
  `NCRBSSB` is empty, and the MIB then carries 0. In FR1, `NCRBSSB` counts
  15 kHz RBs: `cfg.SSBurst.NCRBSSB = (cfg.BandwidthParts{1}.NStartBWP + offset) * c.SubcarrierSpacingCommon/15`,
  with `offset` from `hCORESET0Resources` (below). Verified for FR1 only.
- **Report from the configuration**, not from TS 38.213 tables recalled from
  memory: `[nrb, nsym, offset, pattern] = hCORESET0Resources(floor(c.PDCCHConfigSIB1/16), [ssbSCS c.SubcarrierSpacingCommon], c.MinChannelBW)`,
  where `ssbSCS` is 15 (Case A), 30 (Case B, C), 120 (Case D) or 240 (Case E).
  `cfg.PDCCH` and `cfg.PDSCH` hold one entry per SS block, disabled for blocks
  that are not transmitted. For a transmitted SS block `i`, the PDCCH slot is
  `cfg.PDCCH{i+1}.SlotAllocation` and the SIB1 TBS is
  `info.WaveformResources.PDSCH(i+1).Resources(1).TransportBlockSize`.
- **Conflicts**: if `nrWaveformGenerator` reports `PDSCH{i}`/`PDSCH{j}` or
  `PDCCH{i}`/`SSBurst` conflicts, two SS blocks' SIB1 share a slot, or the
  search space overlaps the SS block. Tell the user, and offer fewer SS blocks
  or another `pdcch-ConfigSIB1`.
- The waveform is 20 ms (FR2 pattern 1: 25 ms). Set `cfg.NumSubframes` after
  the call for another length. The SIB1 content is random bits: there is no
  SIB1 message encoder. In FR1, `c.MinChannelBW = 3` gives the MIB only (no
  SIB1 is defined for 3 MHz). In FR2 the value does not change CORESET 0, but
  3 errors: use 50.

----

Copyright 2026 The MathWorks, Inc.

----

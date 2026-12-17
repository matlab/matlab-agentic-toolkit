# Documentation Links

Fetch these pages for examples, concept pages, or a rule between properties
that this skill does not cover. For property names and defaults,
`help <objectName>` is faster. Each path is relative to `baseUrl`, the 5G
Toolbox documentation of the installed release, from `fetch_product_index` in
the `matlab-read-documentation` skill. Join the two, for example
`baseUrl + "ref/nrwaveformgenerator.html"`, as in "When to Look Up
Documentation" in SKILL.md.

## Waveform Generation

- nrWaveformGenerator (`ref/nrwaveformgenerator.html`)
  — Generate 5G NR waveform. Fetch for: `info` output fields (`ResourceGrids`
  with `ResourceGridBWP`/`ResourceGridInCarrier`, `ResourceGridSSBurst`,
  `WaveformResources`), single-user and multiuser DL/UL examples, code
  generation limits, version history.
- 5G Waveform Generator app (`ref/5gwaveformgenerator-app.html`)
  — Interactive waveform generation GUI. Fetch for: app workflow, import/export,
  transmitting via radio hardware, app limitations. Only when the user asks
  about the app.

## Carrier Configuration Objects

- nrDLCarrierConfig (`ref/nrdlcarrierconfig.html`)
  — Downlink carrier configuration. Fetch for: simplified
  `(FrequencyRange, ChannelBandwidth, SCS)` constructor (R2026a+), top-level
  properties (`FrequencyRange`, `ChannelBandwidth`, `NCellID`, `NumSubframes`,
  `WindowingPercent`, `SampleRate`, `CarrierFrequency`), FR1/FR2 bandwidth
  tables, 3 MHz and CORESET 0 puncturing changes (Version History).
- nrULCarrierConfig (`ref/nrulcarrierconfig.html`)
  — Uplink carrier configuration. Fetch for: simplified constructor,
  UL-specific properties (`IntraCellGuardBands`), PUSCH/PUCCH/SRS cell arrays.
- nrSCSCarrierConfig (`ref/nrscscarrierconfig.html`)
  — SCS carrier configuration. Fetch for: `SubcarrierSpacing`, `NSizeGrid`,
  `NStartGrid` valid ranges and defaults; multi-numerology grid alignment.

## Bandwidth Part and Downlink Channel Configuration Objects

- nrWavegenBWPConfig (`ref/nrwavegenbwpconfig.html`)
  — Bandwidth part configuration. Fetch for: `BandwidthPartID`,
  `SubcarrierSpacing`, `NSizeBWP`, `NStartBWP`, `CyclicPrefix`.
- nrWavegenPDSCHConfig (`ref/nrwavegenpdschconfig.html`)
  — PDSCH configuration for waveform generation. Fetch for: `Modulation`,
  `NumLayers`, `NumCodewords`, `MappingType`, `SymbolAllocation`,
  `SlotAllocation`, `PRBSet`, `Coding`, `TargetCodeRate`, `Power`, `DMRSPower`,
  `PTRSPower`, `VRBToPRBInterleaving`, `RVSequence`, `DataSource`, `NID`,
  `RNTI`. DM-RS and PT-RS are sub-objects (next two entries).
- nrPDSCHDMRSConfig (`ref/nrpdschdmrsconfig.html`)
  — PDSCH DM-RS sub-object (`PDSCH{k}.DMRS`). Fetch for:
  `DMRSConfigurationType`, `DMRSTypeAPosition`, `DMRSLength`,
  `DMRSAdditionalPosition`, `DMRSPortSet`, `NumCDMGroupsWithoutData`; port
  limits for more than 4 layers.
- nrPDSCHPTRSConfig (`ref/nrpdschptrsconfig.html`)
  — PDSCH PT-RS sub-object (`PDSCH{k}.PTRS`, enabled by `EnablePTRS`). Fetch
  for: `TimeDensity`, `FrequencyDensity`, `PTRSPortSet`, `REOffset`.
- nrWavegenPDCCHConfig (`ref/nrwavegenpdcchconfig.html`)
  — PDCCH configuration for waveform generation. Fetch for: `SearchSpaceID`,
  `AggregationLevel`, `AllocatedCandidate`, `RNTI`, `Coding`, `Power`,
  `DMRSPower`, `SlotAllocation`, `Period`.
- nrWavegenSSBurstConfig (`ref/nrwavegenssburstconfig.html`)
  — SS burst configuration. Fetch for: `Enable`, `BlockPattern`,
  `TransmittedBlocks`, `Period`, `Power`, `SubcarrierSpacingCommon`, `NCRBSSB`,
  `KSSB`, `DMRSTypeAPosition`.
- nrWavegenCSIRSConfig (`ref/nrwavegencsirsconfig.html`)
  — CSI-RS configuration. Fetch for: `Enable`, `BandwidthPartID`, `CSIRSType`,
  `NumRB`, `RBOffset`, `RowNumber`, `SymbolLocations`, `SubcarrierLocations`,
  `Density`, `CSIRSPeriod`, `Power`, `NID`.
- nrCORESETConfig (`ref/nrcoresetconfig.html`)
  — CORESET configuration. Fetch for: `CORESETID`, `FrequencyResources` (6-RB
  groups), `Duration`, `CCEREGMapping`, `REGBundleSize`, `InterleaverSize`,
  `ShiftIndex`, `RBOffset`.
- nrSearchSpaceConfig (`ref/nrsearchspaceconfig.html`)
  — Search space configuration. Fetch for: `SearchSpaceID`, `CORESETID`,
  `SearchSpaceType`, `StartSymbolWithinSlot`, `SlotPeriodAndOffset`,
  `Duration`, `NumCandidates`.

## Uplink Channel Configuration Objects

- nrWavegenPUSCHConfig (`ref/nrwavegenpuschconfig.html`)
  — PUSCH configuration for waveform generation. Fetch for: transform
  precoding, codebook transmission (`TPMI`, `NumAntennaPorts`), frequency
  hopping, interlacing, UCI multiplexing (ACK, CSI part 1/2, CG-UCI, beta
  offsets).
- nrPUSCHDMRSConfig (`ref/nrpuschdmrsconfig.html`)
  — PUSCH DM-RS sub-object (`PUSCH{k}.DMRS`). Fetch for: same layout
  properties as PDSCH DM-RS, plus `GroupHopping`, `SequenceHopping`, `NRSID`
  for transform precoding.
- nrPUSCHPTRSConfig (`ref/nrpuschptrsconfig.html`)
  — PUSCH PT-RS sub-object (`PUSCH{k}.PTRS`). Fetch for: densities, ports,
  `NumPTRSSamples`/`NumPTRSGroups` with transform precoding.

### PUCCH Configuration Objects

- nrWavegenPUCCH0Config (`ref/nrwavegenpucch0config.html`)
  — PUCCH format 0 (short, up to 2 UCI bits plus SR). Fetch for:
  `InitialCyclicShift`, `SymbolAllocation`, group hopping.
- nrWavegenPUCCH1Config (`ref/nrwavegenpucch1config.html`)
  — PUCCH format 1 (long, up to 2 UCI bits). Fetch for: `OCCI`,
  `SymbolAllocation`, frequency hopping.
- nrWavegenPUCCH2Config (`ref/nrwavegenpucch2config.html`)
  — PUCCH format 2 (short, more than 2 UCI bits). Fetch for: `PRBSet`,
  `NumUCIBits`, scrambling (`NID`, `RNTI`).
- nrWavegenPUCCH3Config (`ref/nrwavegenpucch3config.html`)
  — PUCCH format 3 (long, more than 2 UCI bits). Fetch for: `Modulation`,
  `PRBSet`, frequency hopping, `AdditionalDMRS`, UCI part 2.
- nrWavegenPUCCH4Config (`ref/nrwavegenpucch4config.html`)
  — PUCCH format 4 (long, single PRB, more than 2 UCI bits). Fetch for:
  `Modulation`, `SpreadingFactor`, `OCCI`.

### SRS Configuration

- nrWavegenSRSConfig (`ref/nrwavegensrsconfig.html`)
  — SRS configuration. Fetch for: `NumSRSPorts`, `NumSRSSymbols`,
  `SymbolStart`, `FrequencyStart`, `NRRC`, `CSRS`, `BSRS`, `BHop`, comb
  (`KTC`), `SlotAllocation`/`Period` (there is no `SRSPeriod` property).

## Terrestrial Test Models and FRCs

- 5G NR-TM and FRC Waveform Generation (example) (`ug/5g-nr-tm-waveform-generation.html`)
  — `hNRReferenceWaveformGenerator` usage. Fetch for: NR-TM and PDSCH/PUSCH
  FRC identifiers and the valid bandwidth/SCS/duplex combinations. Set up the
  helper as in the Shipped Examples section of SKILL.md.

## NTN, Sidelink, CA and PRACH Examples

A page exists only from the release that added the example (the NTN preset
page from R2026b). Take the code from the local copy that `copyExampleHelpers`
or `readExampleScript` sets up, not from the page.

- 5G NR NTN Preset Waveform Generation (example) (`ug/5g-nr-ntn-preset-waveform-generation.html`)
  — `hNRNTNPresetConfig` (R2026b+). Fetch for: what each preset family is for
  (NR-SAN TMs, R.PDSCH, R.PDCCH, DL FRCs, UL RMCs, UL FRCs) and the options
  (`OrbitType`, `DuplexMode`, `OCNG`, `LCRB`, parametric construction).
- NR Sidelink Vector Waveform Generation (example) (`ug/nr-sidelink-vector-waveform-generation.html`)
  — Fetch for: the R.PSSCH.2-1.x RMC table, the `NRSidelinkResourcePool`
  parameters, and (R2026b+) S-SSB and PSFCH.
- 5G NR Downlink Carrier Aggregation, Demodulation, and Analysis (example) (`ug/5g-nr-downlink-carrier-aggregation-demodulation-and-analysis.html`)
  — Fetch for: the parameter block, the CC spacing calculation (TS 38.104
  guard bands, channel raster) and the oversampling rate.
- 5G NR PRACH Waveform Generation (example) (`ug/5g-nr-prach-waveform-generation.html`)
  — `hNRPRACHWaveformGenerator`. Fetch for: the `waveconfig` fields
  (`Carriers`, `PRACH.Config`, `PRACH.AllocatedPreambles`, `PRACH.Power`).

## Related Examples

- 5G NR Downlink Vector Waveform Generation (`ug/downlink-carrier-waveform-generation.html`)
  — Fetch for: the complete DL workflow, one section per object (carrier, SS
  burst, BWPs, CORESET/search space, PDCCH, PDSCH, CSI-RS).
- 5G NR Uplink Vector Waveform Generation (`ug/uplink-carrier-waveform-generation.html`)
  — Fetch for: PUSCH for two UEs on two BWPs, with UCI on PUSCH (HARQ-ACK,
  CSI parts 1 and 2) and the CG-UCI option, and the SRS settings, including SRS
  for positioning. Its SRS sequences are configured but disabled. For PUCCH,
  use the next entry.
- 5G NR Uplink with PUCCH Vector Waveform Generation (`ug/uplink-with-pucch-carrier-waveform-generation.html`)
  — Fetch for: PUCCH for three UEs (formats 3, 2 and 0 on two BWPs), with the
  format-specific allocation, hopping and UCI settings. Its PUSCH and SRS are
  disabled. For PUSCH and the SRS settings, use the previous entry.
- EVM Measurement of 5G NR Downlink Waveforms with RF Impairments (`ug/evm-measurement-of-5g-nr-downlink-waveforms.html`)
  — Fetch for: EVM of NR-TM and FRC waveforms after RF impairments (phase
  noise, I/Q imbalance, filter effects, memoryless nonlinearity). Measurement
  is outside this skill's scope.
- 5G NR Downlink ACLR Measurement (`ug/nr-downlink-ACLR-measurement.html`)
  — Fetch for: ACLR measurement and spectral analysis of a generated
  waveform. Measurement is outside this skill's scope.

----

Copyright 2026 The MathWorks, Inc.

----

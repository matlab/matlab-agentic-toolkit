# NTN Presets (NR over Satellite)

Example `5g/NewRadioNTNPresetWaveformGenerationExample`. The example and
`hNRNTNPresetConfig` need R2026b+. The helpers come from `copyExampleHelpers` (Shipped Examples in SKILL.md). Do not set up the example yourself. Values verified on R2026b.

```matlab
ntn = hNRNTNPresetConfig("NR-SAN-FR1-TM1.1", ChannelBandwidth=10, SubcarrierSpacing=15);
[waveform, info] = nrWaveformGenerator(ntn.Carrier);   % ntn.Carrier is an nrDL/ULCarrierConfig
```

Run `help hNRNTNPresetConfig` for every preset name and option. Do not invent
names such as `NTN-FR1-TM3.3`.

| Purpose | Presets | Spec |
|---------|---------|------|
| SAN (satellite base station) transmitter tests | `NR-SAN-FR1-TM1.1`, `-TM1.2`, `-TM2`, `-TM3.1`, `-TM3.2`, `-TM3.3`, `NR-SAN-FR2-TM1.1`, `-TM2`, `-TM3.1` | TS 38.181 |
| UE PDSCH / PDCCH demodulation | `R.PDSCH.x-y.z`, `R.PDCCH.x-y.z` | TS 38.101-5 Annex A.3 |
| UE receiver sensitivity | `DL-Rx-FRC-...` (or `"DL-Rx-FRC-NTN"` with `FrequencyRange`, `MCS`, `SubcarrierSpacing`, `OrbitType`, see below) | TS 38.101-5 Annex A.3.4 |
| UE transmitter (EVM, MPR, ACLR) | `UL-RMC-FR1-NTN-DFT-pi2BPSK`, ... (or `"UL-RMC-NTN"` with `FrequencyRange`, `Waveform`, `Modulation`) | TS 38.101-5 Annex A.2 |
| SAN receiver | `G-FR1-NTN-A1-x`, ... | TS 38.108 |

- The SAN test models have the same per-slot content as the terrestrial NR-TMs:
  TM1.1 (full-band QPSK) for power and emissions, and TM3.1, TM3.2 and TM3.3
  for 64QAM, 16QAM and QPSK EVM.
- The parametric forms take strings, for example
  `hNRNTNPresetConfig("DL-Rx-FRC-NTN", FrequencyRange="FR1", MCS="QPSK 1/3", SubcarrierSpacing=15, OrbitType="GSO")`.
  A number such as `MCS=5` errors. Run `help hNRNTNPresetConfig` for the values.
- `OrbitType` (`"NGSO"` default, or `"GSO"`) changes the slot pattern of FR1
  DL-Rx FRCs and UL RMCs only. FR2 DL-Rx FRCs ignore it. GSO patterns are long,
  and the preset sets `NumSubframes` to cover them (UL RMC: 320 at 15 kHz, 640
  at 30 kHz). Read `ntn.Carrier.NumSubframes` rather than computing it.
- Read the result from the preset, not from a hand calculation: the pattern is
  in `ntn.Carrier.PUSCH{1}.Period` and `.SlotAllocation`, and the transport
  block sizes are in `[info.WaveformResources.PUSCH(1).Resources.TransportBlockSize]`
  (`PDSCH` for DL). Slots without data give 0, so report the unique nonzero
  values.
- The preset's values are the reference setup. Display `ntn.Carrier` before
  changing anything, and change only what the task asks for.

----

Copyright 2026 The MathWorks, Inc.

----

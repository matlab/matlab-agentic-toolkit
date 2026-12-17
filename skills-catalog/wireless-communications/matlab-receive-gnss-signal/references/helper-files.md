# Copy Receiver Helper Files from the Shipping Examples

## How to copy

Open the example once, then copy its helpers and data into the project folder,
so the receiver code does not depend on the example folder staying on the path:

```matlab
projectFolder = pwd;                                  % REPLACE: your project folder
openExample("shared_nav_satcom/EndtoEndGPSLNAVReceiverExample");
exFolder = pwd;                                       % openExample changes to the example folder
copyfile(fullfile(exFolder,"Helper*.m"), projectFolder);
copyfile(fullfile(exFolder,"*.mat"), projectFolder);
cd(projectFolder)
```

## Files per chain

| Chain | Source example | Files the receiver uses |
|-------|----------------|-------------------------|
| GPS L1 C/A | `shared_nav_satcom/EndtoEndGPSLNAVReceiverExample` | `HelperGPSCACodeCarrierTracker.m`, `HelperGPSLNAVDataDecode.m`, `HelperGPSLNAVWordDecode.m`, `HelperGNSSSatelliteStates.m`, `HelperGPSConvertTime.m`, `HelperGPSNavigationConfig.m`, `receiverPositionProperties.mat` |
| Galileo E1B | `shared_nav_satcom/GalileoGNSSReceiverPositioningExample` | `HelperGNSSSignalAcquirer.m`, `HelperGNSSSignalTracker.m`, `HelperGalileoINAVFrameSynchronize.m`, `HelperGalileoNavigationData.m`, `HelperGNSSConvertTime.m`, `GalileoRxPosProperties.mat` |
| NavIC L5/S | `shared_nav_satcom/EndtoEndNavICConstellationSimulationExample` | `HelperGNSSFrameSynchronize.m`, `HelperNavICDataDecode.m`, `HelperNavICConfig.m`, `HelperGNSSConvertTime.m`, `NavICreceiverPositionProperties.mat` |
| NavIC L1-SPS (R2026b+) | `shared_nav_satcom/NavICL1ReceiverPositioningExample` | `HelperGNSSSignalAcquirer.m`, `HelperGNSSSignalTracker.m`, `HelperNavICDataDecode.m`, `HelperNavICSatelliteStates.m`, `HelperGNSSConvertTime.m`, `NavICL1ReceiverPositionProperties.mat`; also the L1 support file in `prefdir` (`references/navic-l1-receiver.md` § Prerequisites) |
| QZSS L1C/A, L1C/B (R2026b+) | `shared_nav_satcom/QZSSReceiverPositioningExample` | `HelperGNSSSignalAcquirer.m`, `HelperGNSSSignalTracker.m`, `HelperGPSLNAVDataDecode.m`, `HelperGPSLNAVWordDecode.m`, `HelperGNSSSatelliteStates.m`, `HelperGNSSConvertTime.m`, `QZSSReceiverPositionProperties.mat` |
| Signal level (any built-in type) | none | `gnssSignalAcquirer`, `gnssSignalTracker` and `gnssBitSynchronize` are built in; no helper needed |

The same examples also contain generation helpers (`HelperGNSSChannel.m`,
`HelperGPSNAVDataEncode.m`, `HelperNavICDataEncode.m`, `HelperAddSatellite.m`,
and others). Those are needed only to synthesize a test signal, not to receive one.

## RINEX files the examples ship

| File | Constellation | Epoch | Used by the receiver for |
|------|---------------|-------|--------------------------|
| `GODS00USA_R_20211750000_01D_GN.rnx` | GPS | 24-Jun-2021 | Example signal source only |
| `CUIB00BRA_R_20251762130_15M_01S_MN.rnx` | Galileo | 25-Jun-2025 | Timetable variable names for `gnssconstellation` |
| `IITK00IND_R_20243400400_01H_MN.rnx` | NavIC | 05-Dec-2024 | Timetable variable names for `gnssconstellation` |
| `BRDC00IGS_R_20261480000_01D_MN.rnx` | QZSS (multi-GNSS broadcast) | 28-May-2026 | Example signal source only |

The NavIC L1 example reads the same NavIC file, through `HelperNavICRINEX2Config`,
only to generate its simulated signal.

Read them with `rinexread` (Navigation Toolbox) after `openExample`.

## Notes

- Copy all files for the chain up front.
- **One chain per folder.** Same-named helpers differ between examples. In
  R2026b the NavIC L1 and QZSS examples ship the same `HelperGNSSSignalAcquirer.m`
  and `HelperGNSSSignalTracker.m`, which accept `"NavIC L1P"`/`"NavIC L1D"` and
  `"QZSS C/B"`, but the Galileo example's copies do not, and `HelperNavICDataDecode.m` differs between the L1
  and L5/S examples. Copying a second example over the first replaces them
  without warning.
- Example helpers can change between releases. If a helper call errors, read the
  helper's source in the example folder before changing your own code.

----

Copyright 2026 The MathWorks, Inc.

----

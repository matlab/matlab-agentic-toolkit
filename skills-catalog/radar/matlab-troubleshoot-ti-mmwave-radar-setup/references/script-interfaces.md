# Look Up Script Inputs and Report Fields

Every entry point takes name-value arguments and returns one `report` struct. A call without an output variable prints nothing.

**Every report has:**
- `Domain`, `Applicable`, `Findings`, `Notes`.
- Each finding has `Confidence` (`Confirmed` / `Likely` / `Informational`), `Classification`, `Summary`, `RecommendedAction`, `OfficialFixStep`, `Evidence`.
- `Summary`, `RecommendedAction` and `Notes` are user-facing.
- `Classification` and `Evidence` are for you.
- There is no `Id` or `Name` field. Print a report with `for f = report.Findings, fprintf("[%s] %s\n%s\n", f.Confidence, f.Summary, f.RecommendedAction); end` and `fprintf("Note: %s\n", report.Notes)`. `disp` cuts each Note short and shows empty fields. In a triage report, `TopFinding` is `Findings(1)`, so don't print it separately.

`Dependencies` (every script) injects test stubs; leave it unset.

## `triageRadarSetup`

| Input | Default | Use |
|---|---|---|
| `Symptom` | `""` | The user's own words. Simulink-path wording makes `Applicable` false. |
| `BoardName` | `""` | For example `"AWR6843ISK"` or `"TI AWR6843ISK"`. |
| `CaptureCard` | `"Auto"` | `"Yes"` / `"No"` / `"Auto"` (from the symptom). |
| `CfgFile` | `""` | The user's `.cfg` file. |
| `DeviceChain` | `""` | `"TDM"` / `"DDM"`, the chain the board reports. |
| `ObservedElapsedSec` | `NaN` | When capture stopped, seconds after start. |
| `InstallLogFile` | `""` | Log from the hardware setup "Troubleshooting Information" link. |
| `ObservedFlashElapsedSec`, `ObservedFlashLogSilenceSec` | `NaN` | Flash time so far, and time since the log last changed. |
| `Workflow` | `"Standard"` | `"ProcessingChain"` when switching the TDM/DDM chain in hardware setup. |
| `FlashFailed` | `false` | The user reports Flash Binary failing or hanging. A symptom naming Flash Binary or a failing flash also sets it. With a capture card in use, the hardware setup check also looks at whether the DCA1000 was powered. |
| `SupportedBoards` | empty | The live supported-board list for the release. |
| `RunOnlineChecks` | `false` | Sends the read-only `version` command. Needs consent. |
| `RunConnectionTest` | `false` | Runs the DCA1000 connection test, which resets the capture card and the radar board. Needs consent. |
| `CompareTo` | empty | The earlier `report.Fingerprint`, or area names only (`"SerialPort"`, `"DCA1000Network"`, `"RadarCfgFile"`, `"Provisioning"`). Rechecks those areas and fills `Progress`. |

**Report adds:**
- `TopFinding`.
- `HealthyConnection`.
- `DomainReports`: each area's own report.
- `DomainErrors`: raw error text; never show it.
- `Fingerprint`: outstanding findings as `"Domain|Classification|Confidence"`; pass it back as `CompareTo`.
- `Progress`: `Resolved`, `StillOpen`, `New`, `NotRechecked`, each a list of fingerprint entries.
- `HealthyExceptCfg`: `true` when only the `.cfg` file's own findings stand in the way (findings from the board's answer still count); pass it to a `TestAnyway` file test.
- On a non-Windows host it returns `Applicable` `false` with the Windows-only Note, and runs no area; `HealthyConnection` is then `false`.

## `classifyErrorTranscript`

| Input | Default | Use |
|---|---|---|
| `Text` | `""` | The pasted output; a string array is joined with newlines. |
| `File` | `""` | A saved log or console file for a long session, read instead of (or after) `Text`. Read only. |
| `BoardName` | `""` | The board the user named. An unsupported-command finding then names the file TI ships for it, in the support package's `configfiles` folder. |

**Report adds:**
- `FindingDomains`: the area of each finding (`"SerialPort"`, `"DCA1000Network"`, `"RadarCfgFile"`, `"Provisioning"`).
- Besides the support package's own messages, it knows one message from outside its catalog, by an English phrase: "invalid class" at Flash Binary (`FlashInvalidClass`).
- `NextDomain`: the top finding's area, or `""`.
- `FindingLines`: the line where each finding's message starts. A Note names the earlier line that most likely explains a later no-data error.

## Area diagnostics

| Script | Inputs (default) | Report adds |
|---|---|---|
| `diagnoseSerialPortConnection` | `BoardName`, `SupportedBoards`, `Baud` (115200), `EnumerationPasses` (2), `PassIntervalSeconds` (3) | The check for a port held by this MATLAB session needs R2024a (`serialportfind`), and naming another MATLAB session as the holder needs R2025a (`matlabProcessID`); each is skipped on older releases |
| `diagnoseDCA1000Network` | `HostIP` ("192.168.33.30"), `DCA1000IP` ("192.168.33.180"), `ConfigPort` (4096), `DataPort` (4098), `BoardName`, `RunConnectionTest` (false; resets the card and board, needs consent), `RecordLocation` ("" = no recording check) | — . For a missing rule or one on the wrong profile, a Note starting "For your IT administrator" gives the PowerShell commands (text only, never run) |
| `diagnoseRadarCfgFile` | `CfgFile`, `BoardName`, `DeviceChain`, `ObservedElapsedSec`, `RunOnlineChecks` (false; only with consent: sends the read-only `version` command, and up to twice more as a fixed sequence, not a retry, to read the platform or processing chain from the raw reply), `ConfigPort` ("" = the one detected), `UDPPacketDelay` (25 µs, 5–500; raw-data rate check), `ForRawCapture` (false; true checks the file the way `dca1000` reads it, for example ADC logging on low-power boards; triage sets it when `CaptureCard="Yes"`) | — |
| `diagnoseProvisioningIssues` | `InstallLogFile`, `ObservedFlashElapsedSec`, `ObservedFlashLogSilenceSec`, `NormalFlashSec` (120), `BoardName`, `Workflow`, `FlashFailed` (false), `CaptureCardConnected` (false) | — |
| `resetRadarBoard` (Ask First) | `BoardName` (required), `Confirm` (false = check only). Uses the support package's reset routine, or on releases without it runs `xds110reset` from the same preference | `ToolPath` (the `xds110reset` location from the preferences). Findings: `BoardResetAvailable`, `BoardReset`, `BoardResetFailed`, `BoardResetManual`, `ResetToolNotFound` |

## `evaluateBoardSetupAnswers`

| Input | Default | Use |
|---|---|---|
| `BoardName` | `""` | For example `"AWR6843ISK"` or `"TI AWR6843ISK"`. |
| `Mode` | `"Run"` | `"Flash"` (Flash Binary) or `"Run"` (functional mode). |
| `Switches` | `""` | Positions as printed on the board: `"S1.1=ON, S1.3=ON"`, `"S3 OFF"`, `"J17 closed"`. The SOP name in the checklist also works. |
| `ResetAfterSOPChange` | `"Unknown"` | `"Yes"` / `"No"` / `"Unknown"`. For this and the other Yes/No/Unknown answers, "I can't find it" or "Not sure" is `"Unknown"`. |
| `PowerLED` | `"Unknown"` | `"On"` / `"Off"` / `"Unknown"`. |
| `ExternalSupply` | `"Unknown"` | `"Yes"` / `"No"` / `"Unknown"`: a supply besides USB is connected. |
| `USBPort` | `""` | The USB connector in use, as printed (for example `"J5"`, `"FTDI_USB"`). |
| `Unsure` | `false` | The user can't tell which switch is which; adds the `mmWaveRadarSetup` switch-picture suggestion. |
| `ReadingSource` | `"Customer"` | `"Photo"` when you read the positions from the user's photo. |
| `ReadingConfirmed` | `false` | `true` once the user confirmed or corrected the photo reading. Without it, a photo reading returns only `PhotoReadingNotConfirmed`, with the reading to show back. |

**Report adds:** `Checklist` (the board's row, or empty).

**Findings:** `SOPWrongForMode`, `FixedSwitchWrong`, `SOPSettingUnrecognized`, `ResetNeededAfterSOPChange`, `NoPowerLED`, `PowerSupplyNeeded`, `WrongUSBPort`, `SOPMatchesMode`, `BoardNotInChecklist`, `PhotoReadingNotConfirmed`.

## `prepareRecordingTools`

Opening a page or app, and saving, each need the user's yes.

| Input | Default | Use |
|---|---|---|
| `BoardName` | `""` | Required. The board used with the DCA1000. |
| `Action` | `"Info"` | `"Info"` (read-only), `"OpenDownloadPage"`, `"OpenSetup"`, `"Validate"`, `"Save"`. |
| `InstallFolder` | `""` | The mmWave Studio install folder, for `"Validate"` and `"Save"`. |
| `AcceptUntestedVersion` | `false` | Let `"Save"` keep a folder hardware setup accepts with a warning. Only after its own yes. |
| `Confirm` | `false` | Required `true` for `"Save"` to write. |

**Report adds:**
- Required version and TI pages: `RequiredVersion`, `ToolName`, `DownloadUrl`, `LicenseUrl`.
- Default install: `DefaultFolder`, `DefaultFolderValid`.
- Action results: `Valid`, `Saved`, `Opened`.

## `confirmRadarStreaming`

Touches hardware; call it only after the user says yes.

| Input | Default | Use |
|---|---|---|
| `HealthyConnection` | `false` | Must be `true` (from the triage), or nothing runs. |
| `BoardName` | `""` | Required. |
| `DeviceChain` | `""` | `"TDM"` / `"DDM"`; when unset, the board's own reply decides. |
| `ConfigPort` | `""` | Control port, when more than one board is connected. |
| `Reads` | `6` | Frames to read, 1–20. The read-rate check needs at least 6. |
| `DurationSec` | `0` | Watch the stream for this many seconds (at most 300) instead of `Reads` frames; stops at the first failed or empty read. The first `Reads` frames give the board verdict; `StreamingSustained` or `StreamingDegraded` (when, after how many frames, slowed or not) report the rest. Needs its own yes, with the duration stated. |
| `CfgFile` | `""` | A file to test: the user's own, a `proposeCfgFix` copy, or a TI-shipped file (`CfgFileStreams` / `CfgFileStreamFailed`, never the board verdict). Its own yes; no capture-card or recording stage. Likely short-frame-period and chirp-duty findings are reported with the result, not refused; other Confirmed or Likely findings refuse it unless `TestAnyway`. |
| `TestAnyway` | `false` | Test the file despite its own `.cfg` findings (they stay in `Findings`); findings from the board's answer still block. Pass `HealthyConnection=report.HealthyExceptCfg`. Its own yes, naming the findings. |
| `RestartCheck` | `false` | After the read or the watch, stop and start the board once more with the same file (3 frames) and check it still answers (`RestartWorked` / `RestartFailed`; a failure empties `VerifiedCfgFile`). Part of the test's own yes: say the test includes a stop and restart. For dropped frames or a hang after a stop, use it with `DurationSec` of 60 or more. Not with `CheckCaptureCard` or `CheckRecording`. |
| `ReadMode` | `"latest"` | `"oldest"` reads every frame in order and checks whether MATLAB falls behind the board. The re-check after a `HostReadSlow` finding; needs its own yes. |
| `CheckCaptureCard` | `false` | Capture-card stage (R2024b or later), with the raw read timing. Needs a second yes. |
| `CheckRecording` | `false` | Recording stage: 5 s `startRecording` with the shipped raw-data file into a new temp folder (kept), read back and log-checked. Needs its own yes. |

**Report adds:**
- `VerifiedCfgFile`: the file that passed, only after `BoardStreaming` or a `CfgFileStreams` that set nothing aside; `""` otherwise.
- `TestedCfgFile`: the file the board ran, whatever the result (`""` when refused before the run).
- `StreamingCheck`: summary numbers only.
  - `FramesRequested`, `FramesRead`.
  - `ConfiguredFramePeriodSec`, `MedianReadIntervalSec`.
  - `DataReturned`, `BoardResponsiveAfter`.
  - `RawFramesRead`, `RawFrameSamples`, `ExpectedRawFrameSamples`, `RawMedianReadIntervalSec`, `RawFramePeriodSec`.
  - `RecordedFrames`, `ExpectedRecordedFrames`, `RecordingFolder`.
  - `ReadMode`; in oldest mode also `BoardTimeSpanSec`, `ReadTimeSpanSec`, `LagGrowthSec`.
  - `DurationSec`, `FramesWatched`, `StoppedAfterSec` (a watched run; `NaN` when it did not stop).

## `proposeCfgFix`

Only for the user's own `.cfg`: a listed fix for a diagnosed issue, or a guided edit the user asked for; writes only with `Confirm`.

| Input | Default | Use |
|---|---|---|
| `CfgFile` | `""` | The user's `.cfg` file. Required. A shipped file is refused. |
| `BoardName` | `""` | Required. |
| `Fix` | `""` | One or more of `"RestoreMissingCommand"`, `"MakeContinuous"`, `"LengthenFramePeriod"`, `"WidenDetectionRange"`, `"WidenAngleLimits"`, `"KeepStaticObjects"`, `"FitMemoryBudget"`, `"FitDataRate"`, `"FitAdcWindow"`. Refused: `"AntennaMask"`, `"ChannelInterleave"`, `"ProcessingChain"`, `"ChirpProfile"`, `"UnrecognizedCommand"`. |
| `Reduce` | `""` | Memory, data-rate and ADC-window fixes: `"Loops"`, `"Samples"`, `"FramePeriod"` (data rate) or `"RampEnd"` (ADC window). Unset: the choices are listed (`CfgFixChoiceNeeded`) and nothing is proposed; `FitAdcWindow` proposes a later ramp end when it fits, otherwise fewer samples. |
| `Edit` | `""` | Guided edit, not combined with `Fix`: `"<command>.<Setting>=<value>"`, `"<command>(<k>).<Setting>=<value>"` (the k-th line of that command) or `"chirpCfg(<k>)=remove"`; the parser's setting names (`FrequencySlope`, `TxAntennaMask`, `Limits`), values in the file's own units; a two-value setting takes both (`"cfarFovCfg(1).Limits=0 15"`). Rules: "Guided edit" in `cfg-tuning-rules.md`. |
| `TargetAngleDeg` | `NaN` | The azimuth angle for `"WidenAngleLimits"` (required for it). |
| `UDPPacketDelay` | `25` | Capture card packet delay in us, for `"FitDataRate"`. |
| `FramePeriodMs` | `NaN` | A user-chosen period for `LengthenFramePeriod`, at least 33.3. |
| `KeepFramePeriod` | `false` | The user asked to keep their frame period: the keep option of `Choices` becomes the recommended one. |
| `Confirm` | `false` | Writes the new file. Only after the user approves the diff. |
| `OutputFolder` | `""` (next to the original) | Never inside the MATLAB or support package installation. |

**Report adds:**
- The proposal: `Fix`, `Changes`, `Diff`, `DefaultCfgFile` (the board default the values came from), `GuiOutputs` (outputs a restored output-selection line turns on).
- The copy: `ProposedFile`, `WrittenFile`, `CheckedOffline` (offline checks passed; never means it ran on a board).
- `Tradeoff`: `Before` and `After` capability for the memory, data-rate and ADC-window fixes. Each is a struct with `MaxRangeM`, `RangeResolutionM`, `MaxSpeedMps`, `SpeedResolutionMps`, `FrameRateHz`; print a field, not the struct: `fprintf("Max range %.1f -> %.1f m\n", r.Tradeoff.Before.MaxRangeM, r.Tradeoff.After.MaxRangeM)`.
- `Edit` and `DependentChanges` (`Reason`, `Edit`, `Required`; one entry's `Edit` can hold several strings, so collect them with `[r.DependentChanges.Edit]`); for a guided edit also `Changes`, `Diff` and `Tradeoff`, with `CfgGuidedEditProposed` or `CfgGuidedEditRejected` (a Never setting, a rule problem, or an offline-check problem; required changes listed).
- `Choices` (`LengthenFramePeriod` without `FramePeriodMs`), the recommended one first: `Label`, `Text`, `Recommended` (exactly one), `FramePeriodMs`, `Edit` (for a keep option, the guided edit to run), `WritesFile` (`false` for "keep the file as it is and test it with a long watch": nothing to save; offered when the chirps already fit, and on DDM files, where TI's 50% guide isn't applied). The action says which option the shown changes are.
- `StatedRisk`: for a guided edit past TI's 50% guide or below 33.3 ms, the risk in plain words (`""` when none); the edit is proposed, not refused.
- Findings include `CfgFixChoiceNeeded` (the choices with their trade-offs, in plain words; for memory and data rate nothing is proposed until one is picked with `Reduce`, whose values its `Evidence` names; for the frame period the first option is shown as the proposal) and `CfgFixNotOffered` (with the reason).

## `writeSupportSummary`

| Input | Default | Use |
|---|---|---|
| `Report` | `struct()` | The `triageRadarSetup` report. |
| `BoardName` | `""` | The user's board. |
| `Ports` | empty | COM ports to list; empty lists the ports named in the findings. |
| `FixesTried` | empty | What the user already tried, in their words. |
| `Redact` | `true` | Replace the computer name, user name and user folder paths. |
| `Confirm` | `false` | Write the file. Only after the user says yes. |
| `OutputFolder` | `""` | Required with `Confirm`; outside the MATLAB and support package installation. |

**Result:** `Text`, `ProposedFile`, `WrittenFile`, `Notes`.
- File name: `ti-radar-support-summary-YYYYMMDD.txt`, with `_2`, `_3`, and so on if taken.
- The same content is never written twice.

## `findBoardExamples`

Read-only (public documentation over the web). The fallback for example pages when `matlab-read-documentation` is not available.

| Input | Default | Use |
|---|---|---|
| `BoardName` | `""` | The board, for example `"AWR6843ISK"`; examples naming its family come first. |
| `Release` | `""` | Documentation release, for example `"R2026b"`; unset uses the installed release. A release not yet on the web falls back to the current documentation, with a Note. |
| `MaxResults` | `3` | Examples to return, 1–10. |
| `IncludeCaptureCard` | `false` | Include the DCA1000 raw-data examples. |

**Report adds:** `Examples` (`Title`, `Url`, `Summary`, `ExampleId`, `OpenCommand`) and `Source` (the list address read). `ExampleId` is read from the example's own page, for example `timmwaveradar/GettingStartedTexasInstrumentsMmWaveRadarSensorsExample` (one per page; the verified names resolve and download); `""` with a Note when a page shows none. Digital-twin and Simulink examples are never returned. With no network or no match, `Examples` is empty and a Note says where to look; no link is guessed.

## `summarizeRadarCfg`

Offline, read-only.

| Input | Default | Use |
|---|---|---|
| `CfgFile`, `BoardName` | `""` | Required. |
| `TargetRangeM` | `NaN` | Distance to the objects, m. |
| `TargetSpeedMps` | `NaN` | Fastest speed toward or away from the radar, m/s (sign ignored). |
| `TargetAngleDeg` | `NaN` | Azimuth off the axis, degrees. |
| `StaticTargets` | `false` | The objects do not move. |

**Report adds:** `Capability` (`MaxRangeM`, `RangeResolutionM`, `DetectionRangeM`, `MaxSpeedMps`, `SpeedResolutionMps`, `AzimuthResolutionDeg`, `AzimuthLimitsDeg`, `FrameRateHz`, `StaticClutterRemoved`, `RangeCfarThreshold`, `DopplerCfarThreshold`) and `Alternatives` (`File`, `MaxRangeM`, `DetectionRangeM`, `MaxSpeedMps`).

## `openBoardExample` (Ask First)

| Input | Default | Use |
|---|---|---|
| `ExampleId` | `""` | Required. The `ExampleId` from `findBoardExamples` (or the open command on the example page). Names outside `timmwaveradar/`, `radar/`, `shared_timmwaveradar_fusion/`, and digital-twin or PIL/deployment examples, are refused. |
| `WorkDir` | `""` | Folder for the copy; unset uses MATLAB's example folder (`<Examples folder>/<release>/<component>`). |
| `Confirm` | `false` | `false` only describes what opening does; `true` opens it. Needs the user's yes. |

**Report adds:** `ExampleId`, `WorkDir`, `Opened`, `Files`. Findings: `ExampleOpened`, `ExampleCopiedNotOpened` (no Editor, for example MATLAB without a desktop), `ExampleOpenFailed`, `ExampleNotOpened` (refused name). Opening copies files (downloading them when examples are not installed locally) and changes MATLAB's current folder; existing files are not overwritten.

## `retargetRadarExample`

| Input | Default | Use |
|---|---|---|
| `HealthyConnection` | `false` | Must be `true`, or nothing runs. |
| `BoardName` | `""` | The variant the user confirmed. |
| `DeviceFamily` | `""` | The family the board reported (for example `"xWR68xx"`); narrows `CandidateBoards`. |
| `ExampleFile` | `""` | The user's copy of the example. Unset: return the board name and shipped files only. |
| `ExampleTitle`, `ExampleUrl` | `""` | Used to recognize and exclude digital-twin examples. |
| `CfgFile` | `""` | The shipped `.cfg` to point the copy at; pick from `ShippedCfgCandidates`. |
| `Confirm` | `false` | Writes the copy. Only after the user approves the diff. |
| `OutputFolder` | `""` | Required with `Confirm`; outside the MATLAB and support package installation. |

**Report adds:**
- Board and files: `BoardName`, `BoardSource`, `CandidateBoards`, `ShippedCfgCandidates`.
- The proposed change: `Changes`, `Diff`, `ReviewLines`, `Retargetability` (`CleanSwap` / `ReviewNeeded`).
- The copy: `ProposedFile`, `WrittenFile`.

----
Copyright 2026 The MathWorks, Inc.
----

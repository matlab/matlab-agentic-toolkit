# Run One Area's Diagnostic Directly

Use the section for the area the user's symptom points to, or the area of the finding you are explaining. Call every script through the MATLAB MCP server with `project_path` set to `SKILL_DIR/scripts`, and end the call with `;`. Each `matlab` block below is the `code` to evaluate. Each returns a report struct with `Findings` (each with `Confidence`, `Classification`, `Summary`, `RecommendedAction`, `OfficialFixStep`, `Evidence`) and `Notes`. Relay `Summary`, `RecommendedAction`, and `Notes` as written.

## Interaction tiers: asking the user

Every decision is asked as a choice. Write the question and the numbered options in the answer (the record, and the fallback when the agent has no question prompt or the prompt is dismissed), then ask with the agent's question prompt if it has one.

| Rule | Why |
|---|---|
| With two or more ways to go, the recommended option first, marked "(Recommended)" (never on a yes/no consent question), chosen for the user's stated goal (for example "keep my settings" → the shortest working frame period; "keep my frame rate" → keeping the period with shorter chirps) and with its risk stated | Recommend what the user asked for, not the safest option by default |
| One question per decision; at most 4 questions in one prompt; 2–4 options each, each with what it costs | Fits the question prompts' limits and one screen |
| Each write or board action is its own question, never bundled into another option; follow-on actions (save → default-file check → file test) can be separate questions in one prompt | Keeps "its own yes" true in one interaction |
| Physical steps (reset button, replug, switch positions, the board-checklist questions, a photo check) are asked as *Done / Not yet / I can't find it*, or with the checklist answers as options | The user answers with one click |
| An "Other" or free-text answer acts only when it clearly picks an option and gives the yes; otherwise ask again | "Save and run" alone doesn't pick a frame period |
| Nothing is selected in advance on a consent question | Consent is the user's action |
| A yes covers only what was asked: a yes to save is not a yes to stream | Existing rule |
| Never ask what the request already answers, and ask only where a decision or a yes is needed. A request to fix, open or test is not the yes for a write or a board action: only an explicit yes in the request ("yes, go ahead") is | Too many prompts cost more than they save; consent stays the user's explicit action |

| Decision | Examples | Pattern |
|---|---|---|
| Choose a fix | `.cfg` fix options and `CfgFixChoiceNeeded` (loops or samples; lengthen the period or keep it with shorter chirps); guided-edit dependent changes | Single choice, recommended first; "Other" for a custom value |
| Consent to write | `proposeCfgFix`, `writeSupportSummary`, `retargetRadarExample`, `prepareRecordingTools` Save | Yes/no per file, naming the file |
| Consent to talk to the board | The streaming check, the capture-card and recording stages, the oldest-mode re-check, the watch (with its duration and `RestartCheck`), `RunConnectionTest`, `RunOnlineChecks`, a test anyway | One question per action; several in one prompt when they follow each other |
| Reset | `resetRadarBoard` on XDS110 boards | Yes/no, naming the board |
| Physical step | Reset button, replug, switches, checklist questions, a photo check | *Done / Not yet / I can't find it*, or the checklist answers |
| Set-up path | mmWave Studio (TI's page or `mmWaveRadarSetup`); `RecordingLaunchBlocked` | Single choice, then a separate yes for `setenv` |
| Hand-off | An example to open (1–3), the support summary | Single choice, then a separate yes to open or save |
| Information only | Firewall commands for IT, findings, Notes | No question |

## Serial port — `diagnoseSerialPortConnection`

Run it when the symptom points at a COM port, or MATLAB says the specified COM ports are not available:

```matlab
report = diagnoseSerialPortConnection(BoardName="IWRL6432BOOST");
```

| Classification | Meaning |
|---|---|
| `NotDetected` | No TI port enumerates. Check the cable and power first; if the ports still do not appear, use the USB cable that came with the board. |
| `NotDetected` (Likely; AWR2944EVM, AWR2944PEVM, AWR2E44PEVM, xWR1642BOOST, xWR1843BOOST) | These boards' USB ports appear only with their external supply connected and the USB cable in, and both look the same. The supply LED decides: off or blinking, the supply is missing or unstable; on and steady, the supply is fine and it is a USB issue (reseat the cable). Supply and LED: AWR2944/2E44 boards 12 V on J12, green LED D12, cable in XDS_USB; xWR1642BOOST 5 V 2.5 A on the barrel jack, LED DS2 (5V); xWR1843BOOST 5 V 2.5 A or more on the barrel jack, LED PWR. Other devices' COM ports may still be listed; the drivers are not the cause. |
| `DriverNameMismatch` (Confirmed) / `NotDetected` (Likely); CP2105 boards (AWR/IWR6843ISK, AWR/IWR6843AOPEVM, AWR1843AOPEVM) | With no board ports, the check looks up, read-only, whether the Silicon Labs CP210x driver package `silabser.inf` is installed. Missing: install it through `mmWaveRadarSetup`. Installed: check the cable (a data cable), the USB port and power; the driver is not the cause. Every other board uses XDS110 ports and is never sent to the CP210x driver. |
| `DriverNameMismatch` | Ports enumerate under an unexpected name: the driver step applies. |
| Driver question (any board) | The driver depends on the board's USB chip. CP2105 boards (above) need the Silicon Labs CP210x driver. Every other board (xWR1642BOOST, xWR1843BOOST, IWRL6432BOOST, AWRL6432BOOST, IWRL1432BOOST, AWRL1432BOOST, the AWR2944 family) uses XDS110 ports: their driver comes with **TI UniFlash**, which the Install Third-Party Software step of `mmWaveRadarSetup` installs (the version hardware setup names). A yellow-mark "XDS110" device under Other devices means that step has not run. Name UniFlash and the setup step, not only "the XDS110 driver". |
| `Busy` | The port enumerates but another program or a stale MATLAB session holds it. |
| `FlakyEnumeration` | The port set changed between two scans: cable, hub, or power. Try a direct port and the USB cable that came with the board. |
| `Available` | The port is free; look elsewhere. |
| `Available` / `Busy` port role | Each board port's finding names its role from the support package's own port names: the control port ("XDS110 Class Application/User UART" or "Enhanced COM Port") takes commands and the firmware download; the data port ("XDS110 Class Auxiliary Data Port" or "Standard COM Port") carries the radar data. Relay it, so the user picks the right port in hardware setup. |
| `BoardNote` | Board-specific note (for example, reset the IWRL6432 before creating the object). |
| `MultipleBoardsDetected` | Informational only: more than one TI control port. Secondary context, not the diagnosis. |

- Report the finding and its `OfficialFixStep` (1–5 on the official serial-port troubleshooting page); do not re-derive the diagnosis.
- **Mistake:** treating a busy port as a missing driver. A fresh CP210x driver does nothing for a port held by another session — check the classification first.

### Busy COM port: who holds it (TI Cloud Agent, another MATLAB, a terminal)

Which ports are busy tells you who holds them.
- On Windows, when a port is `Busy` the check also reads, without closing anything, which known port-holding programs are running. It names the likely holder in `Evidence` and tailors `RecommendedAction`. A named holder takes precedence; the busy pattern below is the fallback, and both are stated in the finding.
- The programs it looks for: TI Cloud Agent, UniFlash, Code Composer Studio, mmWave Studio, the DCA1000 command-line tool, serial terminal programs, and another MATLAB session.

| Busy pattern (one board) | Likely holder | Fix |
|---|---|---|
| Control **and** data ports busy | Another MATLAB session or script with a radar or capture-card object still open. The object keeps both ports open until it is cleared | In that session, release and clear the object, or close that MATLAB |
| Data port busy, control port free | A streaming tool left connected, for example the mmWave Demo Visualizer through TI Cloud Agent. It keeps the data port open and opens the control port only per command; the tab can show "Hardware not Connected" | Check whether TI Cloud Agent is running (the check does this). If it is, give its process ID; the user closes the TI web-tool tab and quits the browser, or quits TI Cloud Agent from its system-tray icon |
| Control port busy, data port free | A serial terminal or tool on the board's command-line port | Close it |

- TI Cloud Agent can also take the same COM numbers once Windows gives them to another board.
- TI Cloud Agent keeps using the data port silently while a TI web tool is open in the browser, even when nobody is working in it (an idle mmWave Demo Visualizer tab held an AWR2944EVM's data port).

### Closing the program that holds a port

| Tier | What |
|---|---|
| Always | Name the program and its process ID from the serial check's `RecommendedAction`, and tell the user how to close it: for TI Cloud Agent, close the TI web-tool tab and quit the browser, or quit it from its system-tray icon (an open TI web tool loses its connection). Then rerun the serial check. |
| Never | End any program yourself (`taskkill`, `Stop-Process`, or from MATLAB), even with the user's yes: MATLAB or the tool can still hold the process, and the cleanup is the user's. |

### Reset the board from MATLAB (XDS110 boards) — `resetRadarBoard`

Boards with an XDS110 debugger (xWR1642BOOST, xWR1843BOOST, IWRL6432BOOST, AWRL6432BOOST, IWRL1432BOOST, AWRL1432BOOST, and the MCU+ SDK boards such as the AWR2944EVM) can be reset with TI's `xds110reset` utility, the same one the support package uses before it applies a configuration on MCU+ SDK boards.
- The utility is found from the UniFlash location hardware setup saved in the preferences (`simplelink/imagecreator/bin/xds110reset` in the UniFlash folder).
- The script calls the installed support package's own reset routine when it has one; otherwise it finds the utility from the same preference and runs it once, quoted, as the routine does.
- It resets the one XDS110 board connected and cannot tell which board that is, so it refuses with more than one.
- CP2105 boards (AWR/IWR6843ISK, AWR/IWR6843AOPEVM, AWR1843AOPEVM) have no XDS110: name the board's own reset button instead, asked as *Done / Not yet / I can't find it*.
- A reset also completes a switch change, because the board reads its boot-mode switches when it starts.

| Tier | What |
|---|---|
| Always | `resetRadarBoard(BoardName=...)` without `Confirm`: whether the board can be reset from MATLAB (`BoardResetAvailable`), or why not (`BoardResetManual`: CP2105 board, no XDS110 board detected, or more than one connected; `ResetToolNotFound`: UniFlash not set up or moved). Offer it wherever a reset is the next step. |
| Ask First | The reset: after the user's yes (a yes/no question naming the board), with any `mmWaveRadar` or `dca1000` object released, `resetRadarBoard(BoardName=..., Confirm=true)` once; it reports `BoardReset` or `BoardResetFailed`. Then run the checks again. |
| Never | Reset during a firmware flash, a recording or a streaming check; reset when more than one XDS110 board is connected (the utility picks the first one); retry a failed reset; run `xds110reset` outside `resetRadarBoard`. |

```matlab
r = resetRadarBoard(BoardName="AWR2944EVM", Confirm=true);
```

## DCA1000 network and recording — `diagnoseDCA1000Network`

Run it when the symptom points at the capture card, "no response", or the firewall:

```matlab
report = diagnoseDCA1000Network();
```

- Defaults are the official values (host `192.168.33.30`, DCA1000 `192.168.33.180`, UDP 4096/4098); override only for a non-default setup.
- Causes: `VPNShadowing`, `WrongHostIP`, `NoHostIP`, `AdapterLinkDown`, `CaptureLinkSlow`, `DeviceUnreachable`, `FirewallRuleMissing`, `UDPPortBusy`. All-clear states: `HostIPConfigured`, `DeviceReachable`, `FirewallRulePresent`.
- **The firewall is read as it is enforced** (both allow rules can exist while the firewall still blocks UDP). Rules come from the active policy, including any the organisation sets:
  - `FirewallBlockRule` (Confirmed): an enabled block rule covers the DCA1000 UDP traffic (its ports, address, or this MATLAB program); a block rule overrides any allow rule. The user's firewall manager removes or narrows it. A block rule for the MATLAB program is what Windows creates when its firewall prompt for MATLAB is cancelled; the fix is to allow MATLAB through the firewall. Rules for another MATLAB installation do not count (measured on hardware: a port block rule and a MATLAB-program block rule were each reported and each made the connection test fail).
  - `FirewallLocalRulesIgnored` (Confirmed): the policy for the adapter's network ignores rules created on this PC, so IT must add the rules to the policy.
  - `FirewallRuleWrongProfile` (Confirmed): the rules apply only to other network profiles. A DCA1000 link with a static IP and no gateway is usually a Public network.
  - `FirewallOffForNetwork` (Informational): the Windows firewall is off for that network, so missing rules are not the cause.
  - `OtherFirewallProduct` (Likely): another firewall product is installed; its rules are not visible here.
  - `FirewallRulePresent` means matching allow rules and no block rule; never call the firewall cleared. If the card still does not answer, other security software or IT policy can still block UDP. When TI's own CLI (`DCA1000EVM_CLI_Control.exe fpga`) succeeds but MATLAB receives nothing, suspect a block for MATLAB's inbound UDP first.
- `report.Applicable` is `false` before R2024b (no `dca1000`). Relay it as a result, not an error.
- For `FirewallRuleMissing`, lead with **both an inbound and an outbound UDP rule** (ports 4096 and 4098, local 192.168.33.30, remote 192.168.33.180); one direction alone still blocks the capture card. Give the exact rule parameters from `RecommendedAction`. The diagnostic only reads firewall and adapter state; the user creates the rule.
- **Commands for IT** (`FirewallRuleMissing`, `FirewallRuleWrongProfile`): a Note starting "For your IT administrator" gives PowerShell commands with the values in use. `New-NetFirewallRule` covers only the missing direction(s), on the capture network's profile (or `Any`). `Set-NetFirewallRule` adds that profile to the existing rules. Relay them as text, saying IT reviews and runs them as administrator; never run them or offer to. No commands are given when a block rule covers the traffic or the firewall policy ignores rules created on this PC, because an allow rule created here does not fix those.
- On a hardened host or a non-English Windows display language, a clean adapter or firewall result can under-report. Treat it cautiously and fall back to the official manual steps.
- **Corroborate (optional, hardware connected, Ask First):** `RunConnectionTest=true` adds the support package's own connection test (`HSPConnectionOK` / `HSPConnectionFailed`). It resets the capture card's FPGA and the radar board, so run it only after the user's yes, and never while a recording or capture is running. It checks only that the card answers on its UDP ports; whether radar data reaches the card (Samtec cable, board raw-data output) shows only in a raw read.
- **Recording to a file fails while live streaming works:** pass the board, e.g. `diagnoseDCA1000Network(BoardName="AWR6843ISK");`. It reads the mmWave Studio location hardware setup saved and checks it with the support package's own validator.
  - `RecordingToolsNotConfigured` / `RecordingToolsPathNotFound` / `RecordingToolsMissing` / `RecordingToolsUnsupportedVersion` mean the setup step needs completing; `RecordingToolsConfigured` means the location is fine.
  - `RecordingLaunchBlocked` means this MATLAB session cannot start the tools: the Windows setting `NoDefaultCurrentDirectoryInExePath` stops them starting by name. The agent sets it for the processes it starts, including the MATLAB the MATLAB MCP server starts, so most agent sessions have it. It affects recording only and does not count against a healthy setup.
  - Offer the finding's two choices as a single choice (set-up path, "Interaction tiers"): record from a MATLAB the user starts, or clear the setting for this session only (`setenv("NoDefaultCurrentDirectoryInExePath", "")`; if they pick it, running it is a separate yes). For a setup gap, follow "Recording tools setup" below.
- **Raw data lost in a finished recording:** pass the folder, e.g. `diagnoseDCA1000Network(RecordLocation="<record folder>")`. See "Raw capture loses data or stops" below.
- **Non-English Windows or MATLAB.** Older support package releases had language defects: the DCA1000 Test Connection could fail on a non-English Windows display language, and in a non-English MATLAB option values were translated, so the documented English values were rejected. Both are fixed in R2025a and later. When a correct setup fails only on a non-English machine with an earlier release, say so; as a test, the user can switch the display language to English. This skill's network checks read language-independent data (PowerShell JSON); the text fallback is English-only, so treat its clean results with care. Pasted errors are matched in the user's display language.
- **`CaptureLinkSlow` (Likely):** the capture adapter's link speed, as Windows reports it, is below 1 Gbps. The DCA1000 has a Gigabit port, so something on the path (the port, a hub, dock, switch or adapter) is not Gigabit. Relay the finding's advice: connect directly, or through a USB-to-Gigabit Ethernet adapter. No finding when Windows gives no speed (the ipconfig fallback).
- **A Gigabit hub, dock or switch between the computer and the DCA1000** is not visible to these checks. The connection test has failed on a laptop that reached the card through a hub, while the same cable and radar worked on a PC; a USB-to-Gigabit Ethernet adapter fixed it. When `DeviceUnreachable` or `HSPConnectionFailed` remains with the adapter and firewall clean, ask how the card is connected (directly, or through a hub, dock or switch, or a USB adapter, as options), and advise a direct connection to the computer's Ethernet port or a USB-to-Gigabit Ethernet adapter. A hub, dock or switch can stay only if it is Gigabit Ethernet and carries the capture's data rate: the card sends up to about 313 Mbps at the default 25 µs packet delay, and the `.cfg` check gives the file's own rate ("Raw capture loses data or stops" below).
- **Mistake:** reporting VPN shadowing as a missing firewall rule. A VPN adapter on the `192.168.33.x` subnet has a different fix (disconnect or exclude the VPN).

### Recording tools setup — `prepareRecordingTools`

For a setup gap (`RecordingToolsNotConfigured`, `RecordingToolsPathNotFound`, `RecordingToolsMissing`, or `RecordingToolsUnsupportedVersion`):

1. **Read what the board needs** (read-only):
   ```matlab
   r = prepareRecordingTools(BoardName="AWR6843ISK");
   ```
   It returns:
   - `RequiredVersion`, read from the installed support package (for example mmWave Studio 2.1 for the AWR6843ISK, 3.1 for the AWR2944EVM, 4.1 for the IWRL6432BOOST);
   - `DownloadUrl` and `LicenseUrl`: TI's pages, the same ones the hardware setup screen shows;
   - `DefaultFolder` and `DefaultFolderValid`: whether a supported copy is already installed there.
2. **Let the user choose** (set-up path: a single choice, "Interaction tiers"):
   - **(A) The skill helps.** When the user picks it (picking it is the yes), `Action="OpenDownloadPage"` opens TI's page in their browser. The user signs in to TI, accepts TI's license, downloads, and installs (asked as *Done / Not yet*). Then:
     - `Action="Validate", InstallFolder=...` checks the folder with the support package's own validator.
     - Saving the folder as the board's mmWave Studio location is a second yes (consent to write: a yes/no question naming the folder). Only after it, call `Action="Save"` with `Confirm=true`.
     - The save re-validates and changes only that one saved setting, as hardware setup's own validation screen does. An untested version saves only with `AcceptUntestedVersion=true`, after its own yes naming the version.
   - **(B) Hardware setup.** On a yes, `Action="OpenSetup"` opens `mmWaveRadarSetup`. The user completes its mmWave Studio step.
3. If a supported copy is already installed (`DefaultFolderValid`), option A skips the download: validate and save that folder after a yes.
4. Run `diagnoseDCA1000Network` again to confirm `RecordingToolsConfigured`.

| Tier | Recording tools setup |
|---|---|
| Always | Read and validate the saved location; name the version the support package requires and TI's page from hardware setup. |
| Ask First | Opening TI's download page or `mmWaveRadarSetup` (one yes, for the option the user chose); saving a validated folder (a second yes). |
| Never | Download a file or run an installer; accept a TI license; save a folder that failed validation; call `setpref`/`addpref` directly; open either without a yes. |

## `.cfg` file — `diagnoseRadarCfgFile`

Run it when the board says "unrecognized command", a `.cfg` warning is suspected, creating the radar reports a processing-chain mismatch, or capture stops after a few seconds:

```matlab
report = diagnoseRadarCfgFile(CfgFile="myconfig.cfg", BoardName="AWR2944EVM");
```

**Blockers.** With `BoardName`, the file is parsed with that board family's own parser. Conditions the support package only warns about — invalid channel interleave, invalid antenna mask, an unrecognized command — and its parse errors become Confirmed `CfgBlocker` findings. Do not connect past one: the warning-only cases fail later as a generic no-response timeout that looks like a cable or firewall problem. An unrecognized-command blocker also names the file TI ships for the board. Without `BoardName`, only the file-readability check runs.

**Short frame period.** Below 33.3 ms the report adds a Likely `CfgShortFramePeriod` advisory: frames drop in live streaming, and after a stop (including on release) the board stops responding until it is reset: observed on mmWave SDK 3.6 boards (xWR6843, xWR1642, xWR1843 families), possible on the others. It is not a blocker and shipped files can trigger it; such a file can still be tested on the board after a yes ("Confirm streaming and hand off"). Relay the reset-first advice. If it is the user's own file and they want it fixed, offer `LengthenFramePeriod` (see "Propose a narrow `.cfg` fix"): its `Choices` also offer keeping the period with a shorter chirp idle time or fewer loops, each with its cost and remaining risk. Never edit a shipped file.

### Processing chain TDM/DDM mismatch (AWR2944, AWR2x44P; R2026b and later)

| Classification | Meaning |
|---|---|
| `CfgChainMismatch` | The file's chain (TDM/DDM) differs from the board's, so creating the radar fails. Confirmed when the board reports its chain (online check) or you pass `DeviceChain`; Likely when it comes from the setup saved by the last session. |
| `CfgChainUnsupported` | The board's silicon variant cannot run that chain (the LC variant is DDM-only). When the installed support package's own parse also rejects it, the finding is the same. |
| `FirmwareChainUnsupported` (Confirmed) | The firmware runs a chain the board's silicon variant cannot run (TDM firmware with an LC board name), from the board's own reply or `DeviceChain`: the board name names the wrong variant, or the firmware is wrong. When the installed support package checks it, creating the radar stops with this; otherwise the support package does not check it. |
| `CfgChainUnknown` / chain `CfgBlocker` | The file names no chain. Start from a shipped file. |
| `SavedCfgMissing` / `SavedCfgChainStale` | Creating the radar without a file would silently use the board's default file. |
| `CfgProcessingChain` / `CfgChainMatches` | Informational. |

For a mismatch, offer both fixes as a single choice: a file for the board's chain, or switching the chain in `mmWaveRadarSetup` (ask first; the user runs it). The switch re-flashes the board: if Flash Binary stalls, the recovery is Ctrl+C in MATLAB, relaunch `mmWaveRadarSetup`, then repeat the switch and reset steps. Do not edit the file's commands. If a Likely mismatch came from the saved setup and the user changed the chain since, ask which chain the board runs (TDM / DDM as options) and pass `DeviceChain`.

### Online checks: `version` query, board not responding, flashing mode

**Online checks** (`RunOnlineChecks=true`, connected hardware, the user's go-ahead). Only the read-only `version` command is sent on the control port (`ConfigPort`, or the one the support package detects when there is exactly one). It checks the firmware version and platform against the board name (`BoardVersionMismatch`, `BoardIdentityMismatch`, `BoardIdentityOK`), reads the chain the firmware runs, and reports a Likely `BoardNotResponding` when the port opens but the board does not answer. With no `.cfg` file, `RunOnlineChecks=true` still sends `version` (liveness only), and the triage does the same, so a silent board is never reported as connected.

**How the board answers in each mode** (measured on hardware, AWR6843ISK, mmWave SDK 3.6 demo):

| | Functional mode | Flashing mode |
|---|---|---|
| USB ports in Device Manager | Control and data port | The same two ports; nothing looks different |
| Serial port check | Healthy | Healthy (the ports are fine) |
| Reply to `version` on the control port | Platform, SDK version, device info | Nothing |
| Data port before streaming starts | Silent | Silent |
| Diagnostic | `BoardIdentityOK` | `BoardNotResponding` |

The only sign of a board left in flashing mode is that it does not answer `version`. Bytes alone cannot tell it apart from a command line that stopped answering after a stop, wrong firmware, or the wrong port, and nothing but `version` may be sent to test further. So for `BoardNotResponding`, relay the advice in its order: the boot-mode switches first (the board checklist, or the mmWaveRadarSetup "Enable Functional Mode" picture), then reset, then the firmware hardware setup provides, then the control port. Ask the switch check and the reset as physical steps (*Done / Not yet / I can't find it*). When nothing answered, do not suggest board-name or firmware-version fixes.

### Capture stops after a few seconds (frame count)

Pass `ObservedElapsedSec` with `BoardName`. The diagnostic reads the frame count and frame period from the support package's own parse of the file:

| Result | Meaning — relay it, do not compute a run time yourself |
|---|---|
| `FiniteRunCompleted` (Confirmed) | The file sets a fixed number of frames and the configured run length matches the reported stop. Not a fault; for continuous streaming use a file whose frame count is 0 (the TI-shipped files stream continuously). |
| Note: streams continuously | The frame count is 0, so the stop is not the configured run finishing. |
| Note: run length does not match | The configured run would last a different time, so the frame count is not the reason. |
| Note: check the frame count | The count could not be read (no board name, a parse failure, a subframe file, or an IWRL6432BOOST ES1 file, whose parser misreads it). The Note says where it is: on low-power boards, the last value of `frameCfg`. Low-power files on the other boards (IWRL6432BOOST, AWRL6432BOOST) are checked like the others (checked on hardware with shipped files). |

**A `dca1000` recording that stops after exactly 10 s:** the `dca1000` object's `RecordDuration` defaults to 10 s. Ask whether the user set it (or read it from their code). If not, that is the cause: set `RecordDuration` to the length they want, or `inf` to record until stopped. If they set it longer, say the default is ruled out, then relay the file's findings (for example a frame period below 33.3 ms).

For other stops in a raw capture through the DCA1000, see "Raw capture loses data or stops" below. Host read speed in live reads is `HostReadSlow` (streaming check); do not change the `.cfg` for it.

### The board streams, but the data looks wrong — `summarizeRadarCfg`

Offline and read-only, from the support package's own parse for the board. Pass what the user needs; numbers they did not give are not judged.

```matlab
r = summarizeRadarCfg(CfgFile="my.cfg", BoardName="AWR6843ISK", TargetRangeM=15);
```

| Finding | Meaning |
|---|---|
| `CfgCapability` (Informational) | What the file configures: maximum range and resolution, the range detections are reported within, maximum speed and resolution, azimuth resolution and limits, frame rate, static clutter removal, CFAR thresholds. Relay the numbers; do not compute your own. |
| `CfgRangeBeyondMax` (Confirmed) | The target is beyond the maximum range. |
| `CfgRangeOutsideDetectionLimits` (Confirmed) | Within the maximum range, but outside the file's range limits for detection (`cfarFovCfg`); for example the shipped ISK best-range-resolution file sees 9.8 m but reports detections only to 8.7 m. |
| `CfgSpeedBeyondMax` (Confirmed) | Faster than the maximum speed: the speed folds back, so it is wrong, often with the wrong sign. |
| `CfgAngleOutsideLimits` (Confirmed) | Outside the azimuth limits for detection (`aoaFovCfg`). |
| `CfgStaticClutterRemoved` (Likely) | With `StaticTargets=true`: static clutter removal is on, so objects that do not move are removed. |

With a shortfall, `r.Alternatives` and a Note name the board's shipped detection files that cover the need (raw-data, Linux and subframe files are left out), or say none does. Offer a shipped file first. For the user's own file, `proposeCfgFix` can widen the limits or keep static objects (`WidenDetectionRange`, `WidenAngleLimits`, `KeepStaticObjects`; see the fix table below); for a range or speed beyond what the chirps allow, offer the guided edit when the user asks for that change (chirp, frame and detection-limit values together; "Guided edit" in `cfg-tuning-rules.md`), and otherwise edit nothing. CFAR thresholds are reported, not advised: tuning them is outside this skill.

### Raw capture loses data or stops (DCA1000)

A capture-card overflow finding is a behavioral signal only; relay it as corroboration.

Path: board → 60-pin Samtec cable (LVDS) → capture card memory → Ethernet (paced by `UDPPacketDelay`) → this computer. The card can send about 1456 × 8 ÷ (`UDPPacketDelay` + 12.26 µs) Mbps: 312.6 Mbps at the 25 µs default (measured on hardware, 1 Gbps link). A file that needs more is not refused: the card stores the excess, with **no LED and no error**, until its memory (about 2 GB, estimated) is full; then DDR_FULL and FPGA_ERR light and raw data is lost.

**Offline, any raw-data file** (`diagnoseRadarCfgFile` with `BoardName`; pass `UDPPacketDelay` if the user set one): the rate comes from the support package's own parse and the board's bytes per sample (4 on mmWave SDK 3.6 boards, 2 on MCU+ and low-power boards). It runs only for files that stream raw data. Pass `ForRawCapture=true` for a file used with `dca1000`, so the file is checked the way `dca1000` reads it. When the installed support package itself warns about the same rate as the `dca1000` object is set up or starts recording, this check gives the same verdict before connecting, with the packet delay that fits.

| Finding | Meaning |
|---|---|
| `CaptureRateOK` (Informational) | Rate and share of the card's rate (every shipped raw-data file is at most about 20% at 25 µs). The card is not the limit; look at the recording location and the network adapter. |
| `CaptureRateNearLimit` (Likely) | 80–100% of the card's rate: long captures can lose data. |
| `CaptureRateTooHigh` (Confirmed) | Over the card's rate, with the rough time until its LEDs light and the largest packet delay that fits (80%). A run shorter than that time loses data without any LED, so a clean LED check proves nothing. |
| `CfgAdcWindowPastRampEnd` (Likely, any file) | In a chirp profile, ADC sampling (start time + samples ÷ sample rate) ends after the ramp ends, which TI's chirp timing does not allow. A likely cause of wrong values at the end of every chirp, not a proven one. Not checked for low-power boards. |
| `CfgChirpDutyHigh` (Likely; Informational for MCU+ SDK DDM files, which TI ships above 50%; Confirmed when the chirps take longer than the frame period, which the board cannot run) | The chirps take more than 50% of each frame, the limit in TI's SDK user guides (not checked for low-power boards). `xwr68xx-IQDataStreaming25ms.cfg` is at 80%: its data rate is fine, its chirp timing is the problem. |

**A finished recording** (`diagnoseDCA1000Network(RecordLocation=...)`) reads the TI recorder's log and the recording parameters `startRecording` saved. It gives the same rate verdict as the `.cfg` check, at the packet delay the recording actually used (`CaptureRateNearLimit` / `CaptureRateTooHigh`, starting "The recorded file streams"), plus:

| Finding | Meaning |
|---|---|
| `RecordingPacketLoss` (Likely) | More than 0.2% of packets were lost on this computer (zero-filled). Local drive, an adapter used only for the DCA1000 at 1 Gbps, receive buffers at maximum, antivirus exclusion for the folder. |
| `RecordingOnNetworkLocation` (Likely; Informational when nothing was lost) | Saved to a network location, which loses many more packets than a local drive. |
| `RecordingsBackToBack` (Likely; Informational when the installed support package resets the radar before each recording: the check reads this) | A recording in the folder (or its subfolders) started less than 30 s after the previous one ended. Users have seen such a recording show an extra target or corrupted data, avoided by a board reset or a 30 s wait. The check reads whether the installed support package resets the radar at the start of every recording. If it does, the recordings are protected. If not, give the workaround: press the board's reset button between recordings, or wait about 30 s; do the same before a live stream that follows a recording. Give only the advice for the release the check ran on (the user's MATLAB). |
| `RecordingComplete` (Informational) | The rate fits and at most 0.2% of packets were zero-filled. Any run length; no long recording is needed to confirm a setup. |

**By symptom:**

| Symptom | Check first |
|---|---|
| No raw data from the first read ("No response received from the DCA1000EVM", or "Unable to receive data from the Radar"), network check clean | The Samtec cable and functional mode (`CaptureCardStreamFailed`) |
| Stops after a fixed time | The frame count (`ObservedElapsedSec`, `FiniteRunCompleted`) |
| DDR_FULL and FPGA_ERR LEDs light after some minutes | `CaptureRateTooHigh`; ask when the LEDs lit, and compare with the time it gives |
| Data missing, LEDs off | The recording check: a rate over the limit on a run too short to light the LEDs, or loss on this computer |
| "UDP buffers are overflowing…" while reading with `dca()` | The rate check. Its advice to lower the frame period is the wrong way round: lower the rate (longer frame period, fewer loops or samples) |
| Board misses frames or stops, frame period below 33.3 ms | `CfgShortFramePeriod`, `CfgChirpDutyHigh` |
| An extra target or corrupted data in a recording that followed another one (or a live stream right after a recording) | `RecordingsBackToBack` with the parent folder; advise a board reset between them |
| The same samples look wrong in every chirp (for example the last one far too large) | `CfgAdcWindowPastRampEnd` (the `.cfg` check), then zero-filled and out-of-sequence counts (the recording check) |

Ask for: the board name, the `.cfg` (or the `<prefix>_ConfigFile.cfg` copy in the record folder), the record folder, whether DDR_FULL or FPGA_ERR lit and after how long, and the exact message. Not measured, so do not claim: 100 Mbps links, other PCs or card firmware, low-power boards' packing on the network, whether data after an overflow is usable. For the user's own file, offer `FitDataRate` (the user picks the way, as a single choice); otherwise point to the shipped raw-data files and name what to lower.

## Propose a narrow `.cfg` fix — `proposeCfgFix`

Only for the user's **own** `.cfg` file, and only when a diagnosed issue in it is one of the fixes below. A file that ships with the support package is never edited (the script refuses and names a shipped alternative). With no diagnosed issue, or any other issue, diagnose only.

| Diagnosed issue | `Fix` | What changes | Where the value comes from |
|---|---|---|---|
| A required command is missing (the `.cfg` check reports a missing command) | `"RestoreMissingCommand"` | The missing lines are added | Copied unchanged from the board's shipped default file |
| The run stops on schedule (`FiniteRunCompleted`) and the user wants it continuous | `"MakeContinuous"` | Frame count → 0 | Fixed value; its position comes from the support package's parser |
| A frame period below 33.3 ms (`CfgShortFramePeriod`) or chirps over half the frame (`CfgChirpDutyHigh`) | `"LengthenFramePeriod"` | Frame period → at least 33.3 ms and at least twice the active chirp time (TI's 50% rule, from the support package's parse): the board default's when it meets that, otherwise that minimum in whole ms, or `FramePeriodMs` if not shorter | The support package's chirp timing; the board's shipped default file |
| Objects within the file's range but outside its detection limits, farther or closer (`CfgRangeOutsideDetectionLimits`) | `"WidenDetectionRange"` | `cfarFovCfg` range line (low-power: `rangeSelCfg`): from 0 m to the file's maximum range | The support package's parse. **Not on DDM files** (no such command) |
| Objects outside the azimuth limits (`CfgAngleOutsideLimits`) | `"WidenAngleLimits"` with `TargetAngleDeg` | `aoaFovCfg` azimuth limits widened to the angle | Capped at the widest limit in the board's shipped files. **Not on DDM files** (TI documents it for TDM only) |
| Objects that do not move are missing (`CfgStaticClutterRemoved`) | `"KeepStaticObjects"` | `clutterRemoval` off | **Refused on low-power boards** (TI: must stay on) and on DDM files (no such command) |
| AWR2x44P radar cube over the variant's memory (`CfgMemoryBudgetExceeded`) | `"FitMemoryBudget"` | Fewer chirp loops, or fewer ADC samples (`Reduce`) | The support package's own memory budget |
| Raw data rate over the capture card's (`CaptureRateTooHigh` / `CaptureRateNearLimit`) | `"FitDataRate"` | A longer frame period, fewer loops, or fewer ADC samples (`Reduce`) | The support package's rate model, at `UDPPacketDelay` |
| ADC sampling past the ramp end (`CfgAdcWindowPastRampEnd`) | `"FitAdcWindow"` | A later ramp end when the chirp stays in band, otherwise fewer ADC samples (`Reduce`) | The parse; the band edges in TI's mmWaveLink profile reference (60 GHz parts up to 64 GHz, 77 GHz parts up to 81 GHz) |

The board default is the raw-capture (DCA1000) default when the user's file streams raw data, otherwise the detection default.

**The memory, data-rate and ADC-window fixes change what the radar measures.** Without `Reduce`, `FitMemoryBudget` and `FitDataRate` write nothing and return `CfgFixChoiceNeeded`, listing each way with what it does (maximum range, range resolution, maximum speed, speed resolution, frame rate). Relay the choices as a single choice (choose a fix, recommended first; "Interaction tiers"); call again with `Reduce` set to the one the user picks. Each candidate is checked by the board's own offline checks on a scratch copy (the problem gone, nothing new) and against TI's rules for the values that depend on it (loops, chirp duty, CFAR windows, DC calibration averaging, monitor slices, band edge). The sample rate is never changed. Rules: [`cfg-tuning-rules.md`](cfg-tuning-rules.md).

1. **Propose:** `r = proposeCfgFix(CfgFile=..., BoardName=..., Fix=[...])`.
   - Several fixes in one call make one file.
   - Show `r.Diff` and every Note. Nothing is written yet.
   - For `LengthenFramePeriod`, relay `Choices` as one choice: lengthen the period (the frame-rate change), or keep it with shorter chirps (the speed cost and the remaining risk). Label the one with `Recommended=true` "(Recommended)": the shortest working period, or the keep option when the user asked to keep their frame period (`KeepFramePeriod=true`). The picked keep option's `Edit` runs as a guided edit; a "keep as is" option writes nothing and goes straight to the board test. Below 33.3 ms the board can drop frames and need a reset after it stops; offer the board test as a watch with a restart.
   - For a restored output-selection line, relay the outputs it turns on (`r.GuiOutputs`) and ask, as a choice, whether to keep them or change some.
   - For a fix that changes chirp or frame values, relay the "What changes" Note (`r.Tradeoff` has the numbers) before asking.
   - On AWR2x44P boards, say the board must be reset before the new file is used: these boards do not accept a new configuration while running.
2. **Write, after a yes:** consent to write, a yes/no question naming `<name>_fixed.cfg` ("Interaction tiers"); call again with `Confirm=true` only after the answer. A request to fix the file is not that yes.
   - The fixed copy is a new file named `<name>_fixed.cfg`, next to the original or in `OutputFolder`. The original is never changed.
   - The script re-checks the new file offline. Relay `r.Findings(end)` and call the file "checked offline", never "verified" or "working".
3. **Test it on the board, after a separate yes:** the board itself is judged only with its TI-shipped, unmodified file (detections, and raw data through a DCA1000). Once the board passed that check, offer to test the fixed copy, as its own question (it can share one prompt with the save and the shipped-file check): `confirmRadarStreaming(HealthyConnection=true, BoardName=..., CfgFile=r.WrittenFile)`. The same file test works for the user's own file or another shipped file.
   - It accepts the user's own file, a fixed copy written by `proposeCfgFix`, or another shipped file, when the file passes the same offline checks as the shipped default.
   - It reports `CfgFileStreams` or `CfgFileStreamFailed`: a result for the user's file, never "setup complete". A failure there, after the shipped file passed, points to the file, not the board.
   - If a problem remains (`CfgFixStillBlocked`, or an advisory in `CfgFixWritten`), do not run it, unless the user asks for a test anyway (its own yes, `TestAnyway=true`). Otherwise fix the remaining problem or use a shipped file. Exception: when the only advisories left are the stated risk the user chose (a frame period below 33.3 ms, chirps over TI's 50% guide), offer the file test as a watch of 60 s or more with a stop and restart, as its own question.

| Tier | `.cfg` fix |
|---|---|
| Always | Propose the diff in memory; explain the reason, the trade-off, and the restored outputs; check candidates on a scratch copy in the OS temp folder; re-check the new file offline |
| Ask First | Writing the new file (`Confirm=true`). Running the streaming check with it (a separate yes) |
| Ask First | A guided edit the user asked for (`Edit=[...]`): relay `Diff`, the "What changes" Note and `DependentChanges`; ask about each required change as a choice and call again with the ones they pick; never add them yourself. It is checked offline only, not verified until it streams. Rules: "Guided edit" in `cfg-tuning-rules.md` |
| Never | Edit a shipped file or the original; write inside the MATLAB or support package installation; change channel interleave, `adcCfg`, `lowPower`, TX power or calibration values; change masks, the sample rate, or chirp or frame values outside the fixes above and the guided edit; turn static clutter removal off on a low-power board; convert a file between TDM and DDM; remove or rewrite an unrecognized command; restore radio, antenna, chirp or frame commands; call the file "verified" |

**Mistakes to avoid:**
- **Hand-editing the frame command by position.** The frame period is the fifth value on xWR68xx files but the sixth on AWR2944, where the fifth is the ADC sample count. Use `proposeCfgFix`; it finds the position with the support package's parser.
- **Calling a fixed copy verified.** It is checked offline only until the streaming check passes with it.

**Refusals.** `Fix="AntennaMask"`, `"ChannelInterleave"`, `"ProcessingChain"`, `"ChirpProfile"` or `"UnrecognizedCommand"` returns `CfgFixNotOffered` with what to do instead. Relay it and edit nothing; a mask or chirp change the user asks for goes through the guided edit (`Edit`) instead. On boards whose parser reads the frame count and frame period from the same value, frame edits are refused the same way.

## Re-check after a fix — `triageRadarSetup` with `CompareTo`

- Pass the previous `report.Fingerprint` as `CompareTo`. With only the user's description of the earlier result, pass its area instead, such as `"SerialPort"`.
- Relay the first Note: it says what was resolved and what is next. `report.Progress` lists `Resolved`, `StillOpen`, `New`, and `NotRechecked`.
- A finding counts as resolved only if its area ran again and completed. Otherwise it is `NotRechecked`, never "fixed".
- **Mistake:** re-listing every finding after a fix. The user then can't tell a resolved cause from the next one and thinks nothing worked.

## Hardware setup install and firmware flash — `diagnoseProvisioningIssues`

Run it when the failure is before any connection, in the `mmWaveRadarSetup` "Install Third-Party Software" or "Flash Binary" step:

```matlab
% TEMPLATE — not executable: replace <hwsetup log file> with the log's full path
report = diagnoseProvisioningIssues(InstallLogFile="<hwsetup log file>");
```

- **Install failure:** pass `InstallLogFile`, the log linked under "Troubleshooting Information" on that screen. It classifies `InstallNetworkBlocked` / `InstallPermissionsBlocked` / `InstallAntivirusBlocked`. Without the log there is nothing to classify.
- **Flash hang:** pass both `ObservedFlashElapsedSec` and `ObservedFlashLogSilenceSec`. A long elapsed time alone can be a slow flash that is still progressing; with one signal the diagnostic adds a Note, not a finding. A tripped `FlashHangLikely` (or `ProcessingChainSwitchStall` for AWR2944/AWR2x44P, or `Workflow="ProcessingChain"`) returns the official recovery: Ctrl+C, relaunch `mmWaveRadarSetup`, re-check the SOP switches, reset.
- **Flash failed with a generic message** ("AppImage flash failed", "SPI Bootloader flash failed"): MATLAB does not report why, so do not ask for a response code or guess a cause. Relay the documented recovery from the diagnostic's Note: relaunch `mmWaveRadarSetup`, set the switches for flashing mode, reset the board, and run Flash Binary again.
- **Flash fails with a DCA1000 connected:** pass `FlashFailed=true` and `CaptureCardConnected=true` (the triage sets both from the symptom and `CaptureCard`). `CaptureCardPoweredDuringFlash` (Likely): with the capture card powered on, flashing can fail at random. Relay its advice: power off the DCA1000, reset the radar board, run Flash Binary again, then power the DCA1000 back on.
- **When a flash still fails:** after the fixes, try the USB cable that came with the board (Flash Binary has failed with only "invalid class" until the cable was changed). Then the user tries 2 or 3 more times; then stop and refer them to MathWorks Technical Support with the support summary (`writeSupportSummary`) and the step that failed. Every flash finding's advice ends with this.
- Observational only: it never stops a running flash, retries an install, or touches the board. Interrupting a flash incorrectly can leave the board unusable.

## Confirm streaming and hand off — `confirmRadarStreaming`, `retargetRadarExample`

Only when `HealthyConnection` is `true`. If it stays `false` after the recommended fixes, end with the remaining findings instead.

1. **Offer once,** as a yes/no question (consent to talk to the board, "Interaction tiers"): the setup checks passed; confirming the board streams data reads a few frames and takes about 30 seconds.
2. **On a yes**, run the check. It picks the board's own shipped default `.cfg` (for the chain the board reports), verifies it offline and with the read-only `version` command, reads `Reads` frames (default 6), releases the board, and sends `version` again:
   ```matlab
   r = confirmRadarStreaming(HealthyConnection=true, BoardName="AWR6843ISK");
   ```
   Add `CheckCaptureCard=true` only after a second, separate yes (DCA1000 in use, R2024b or later). It also times the live raw reads against the frame period.
   Add `CheckRecording=true` only after its own yes, when the user records to files: one 5 s `startRecording` with the shipped raw-data file into a new folder under the OS temp folder (kept; give the user `r.StreamingCheck.RecordingFolder`), read back, and the recording check run on it. It does not run when the tools cannot start (`RecordingLaunchBlocked`) or are not set up; relay its Note and follow "Recording tools setup".
3. **Point to the start:** the board name, `r.VerifiedCfgFile` (the finding gives the call to start from: `mmWaveRadar` takes the board name with the "TI " prefix, `mmWaveRadar("TI IWRL6432BOOST")`, while `dca1000` takes it without, `dca1000("IWRL6432BOOST")`; never carry one form over to the other), and 1–3 matching example pages fetched live with `matlab-read-documentation`; if that skill is not available, call `findBoardExamples(BoardName=...)` (add `IncludeCaptureCard=true` when a DCA1000 is in use) and give its `Examples` titles and links. Never guess a link; if it returns none, relay its Note. Exclude digital-twin examples. On a no in step 1, give the same start point from `retargetRadarExample(HealthyConnection=true, BoardName=...)` (no example file: it returns `ShippedCfgCandidates` and writes nothing), and do not say the board streams.

### Streaming check findings

| Finding | Meaning |
|---|---|
| `BoardStreaming` (Informational) | Every frame read with data, and the board still answers. Setup is complete, unless the capture-card stage failed: then it says only the board stage passed. The message states the configured period, not a measured rate (early reads can return buffered frames). |
| `HostReadSlow` (Likely) | Reported together with `BoardStreaming`: reads take at least 1.2 times the frame period, over at least 5 timed reads. For lossless capture, record to a file. Then offer once, as its own yes, the oldest-mode re-check below. |
| `HostReadSlow` (Confirmed, `ReadMode="oldest"`) | Every frame was read in order, but MATLAB took at least 1.2 times as long to read them as the board took to send them (`LagGrowthSec` is how far it fell behind). The probable reason is that processing each frame in MATLAB takes longer than the frame period. Make clear that oldest mode adds a growing delay: each frame returned is older than the last, so the reported data lags further behind the scene. If dropped frames are acceptable, read in the default latest mode (newest frame each read, data stays current). Only when every frame is needed: keep oldest-mode captures short, or record to a file. Do not change the `.cfg` for this. |
| `SmokeTestFailed` (Confirmed) | A read failed, returned no data, or the release failed; the summary names which. Reset the board and run the setup checks again; never retry. |
| `CfgFileStreams` / `CfgFileStreamFailed` | The test of the user's fixed copy (`CfgFile`). Says whether their file streams; the board verdict stays with the shipped-file check. |
| `BoardNotResponding` (Confirmed) | The board streamed but did not answer afterward. Reset it first; the session does not end as healthy. |
| Low-power sensor left running | When the installed support package warns on release that it cannot stop a low-power sensor, or that the reset it uses to stop it failed, the board keeps streaming and cannot answer until it is reset, so it is not asked. Every frame read with data still gives `BoardStreaming` or `CfgFileStreams`; the finding says the board needs a reset before the next connection (only the reset button when the support package's reset failed, with its message quoted), and the restart check does not run. |
| `StreamingSustained` (Informational; Likely when reads slowed) | A watched run (`DurationSec`): every read returned data for the whole time. When MATLAB's reads slowed during the run, a longer live read can start losing frames: record to a file or do less per frame. |
| `StreamingDegraded` (Likely) | A watched run stopped: it says after how many seconds and frames, and whether reads slowed first (MATLAB falling behind: record to a file) or kept pace until the stop (the board or its file: reset, then run the setup checks with that stop time as `ObservedElapsedSec`). Reported next to `BoardStreaming`, which the first frames decide: say the board streams, then that the stream did not hold, and lead with the `StreamingDegraded` advice; do not call the setup complete while it stands. |
| `CaptureReadSlow` (Likely) | Live raw reads (`dca()`) take more than 1.2 times the frame period, so MATLAB falls behind the card; long live reads lose frames or stop with "UDP buffers are overflowing". Record to a file instead, or use a longer frame period. When MATLAB keeps up, the `CaptureCardStreaming` evidence says so (measured on hardware, AWR6843ISK: 94 ms reads at 100 ms). |
| `RecordingVerified` / `RecordingCheckFailed` | The recording stage: frames read back against about duration ÷ frame period (measured on hardware: 50 of 50 in 5 s), with the recording check's findings for that folder. On a failure, do not retry; run the DCA1000 check with `RecordLocation` set to the folder. |
| `CaptureCardStreaming` / `CaptureCardStreamFailed` | The capture-card stage passed (raw samples per frame vs. expected) or failed. Card connected but no raw data on the first read (the support package says "No response received from the DCA1000EVM"): check the 60-pin Samtec cable between board and card, power off. Data started then stopped: check the `.cfg` file. Card not connected: power-cycle the board and capture card, run the network check. |

### Slow reads: oldest-mode re-check (`HostReadSlow`)

Check whether MATLAB falls behind. After a Likely `HostReadSlow`, ask once, as its own yes/no question, whether to re-check; on a yes, run:
```matlab
r = confirmRadarStreaming(HealthyConnection=true, BoardName="AWR2944EVM", ReadMode="oldest");
```
In oldest mode the frame timestamps come from the board's own frame count, so a growing gap between board time and read time shows the host is the bottleneck, not the board or the link. Measured on hardware, an AWR2944EVM with its shipped DDM default: 40 of 40 frames, 50 ms apart, none skipped, and MATLAB 2.0 s behind after 40 reads.

### Watch the stream for longer: capture stops after a while (`DurationSec`)

When the user says live data stops, degrades, drops frames, or the board hangs after a stop, make the test a watch with a stop and restart: its own yes/no question that states the duration (60 s or more, at most 300 s), that it reports when and why the stream stops, and that it ends with a stop and restart. On a yes, run it once:
```matlab
r = confirmRadarStreaming(HealthyConnection=true, BoardName="AWR6843ISK", DurationSec=60, RestartCheck=true);
```
It uses the same shipped file and releases the board in the same way. It stops at the first failed or empty read, and is never retried. Relay `StreamingSustained` or `StreamingDegraded`, then `RestartWorked` or `RestartFailed`. If the user gives a stop time longer than 300 s, say the watch cannot reach it; record to a file instead and check the recording.

### Adapting a published example (retarget, on request only)
1. List the examples that connect to the board live with `matlab-read-documentation` (or `findBoardExamples`) and ask which is closest (hand-off: a single choice of 1–3 examples). Do not offer the digital-twin examples; point to their documentation pages.
2. The board family can be read, its variant (for example ISK vs. AOPEVM) cannot. Call `retargetRadarExample(HealthyConnection=true, DeviceFamily=...);` and ask the user to pick from `CandidateBoards` (a single choice).
3. Open the example: with its own yes (picking the example is not that yes), `openBoardExample(ExampleId=..., WorkDir=..., Confirm=true)` (say first that it copies or downloads the files into that folder and changes MATLAB's current folder), or the user runs its `OpenCommand`. Then propose the change, with `ExampleFile` set to the main file in that folder:
   ```matlab
   % TEMPLATE — not executable: replace <example folder> with the WorkDir the example was opened in
   c = retargetRadarExample(HealthyConnection=true, BoardName="TI AWR2944EVM");
   r = retargetRadarExample(HealthyConnection=true, ExampleFile=fullfile("<example folder>", "Example.m"), BoardName="TI AWR2944EVM", CfgFile=c.ShippedCfgCandidates(1), OutputFolder="<example folder>");
   ```
   Pick `CfgFile` from `r.ShippedCfgCandidates` (the board's own defaults first). Show `r.Diff`, every `r.ReviewLines` entry, and `r.Retargetability` (`CleanSwap` or `ReviewNeeded`). Nothing is written yet.
4. Only after the user approves the diff (consent to write: a yes/no question naming the file), call again with `Confirm=true` (`r.WrittenFile`).

### Tiers: streaming check, recording, and example hand-off

| Tier | Streaming check and example hand-off |
|---|---|
| Always | Offer the streaming check once; pick and verify the shipped default `.cfg`; give the board name, verified `.cfg`, and example pages; propose an example change in memory with the diff and review lines. Exclude digital-twin examples. |
| Ask First | The streaming check (explicit yes). The capture-card stage (a second yes). The recording stage (`CheckRecording`, its own yes; shipped raw-data file only, new folder under the OS temp folder). The oldest-mode re-check after `HostReadSlow` (its own yes). Watching the stream for longer (`DurationSec`, its own yes, with the duration stated). Clearing `NoDefaultCurrentDirectoryInExePath` with `setenv` for `RecordingLaunchBlocked` (this MATLAB session only, after the user picks that choice and says yes; then ask again before re-running the check). Opening an example (`openBoardExample`, `Confirm=true`). Writing an example copy (`Confirm=true`, outside the MATLAB and support package installation, never over a file with different content). |
| Ask First | A file test (`CfgFile`): the user's own file, a fixed copy, or another shipped file, after its own yes; never the board verdict. Below 33.3 ms, say the board may need a reset after the stop; if it goes silent, offer `resetRadarBoard` (XDS110) or name the reset button (ISK, AOP). A test despite the file's own findings: name them, get a separate yes, call with `TestAnyway=true, HealthyConnection=report.HealthyExceptCfg`; it does not clear them. |
| Never | Retry a failed streaming check; call a file test the board verdict; leave the radar object open; say "streaming" unless the check passed; edit the shipped example; call a `ReviewNeeded` copy ready to run. |

----
Copyright 2026 The MathWorks, Inc.
----

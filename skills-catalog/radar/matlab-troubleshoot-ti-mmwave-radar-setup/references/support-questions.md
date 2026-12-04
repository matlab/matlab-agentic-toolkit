# Answer "Is My Board, SDK, or Release Supported?"

Use this when the user asks whether a board, a TI SDK version, a capture card workflow, or their MATLAB release is supported, before any troubleshooting.

## Steps

1. **Pin the release.** Find the user's MATLAB release (`ver`). If they plan to upgrade, ask which release.
2. **Fetch the live pages for that release** with `matlab-read-documentation` (for example pages only, `findBoardExamples` also works when that skill is not available):
   - the Radar Toolbox "Supported Boards" page for TI mmWave radar, for the board list and what each board supports (detections, DCA1000 IQ capture, deployment);
   - the Radar Toolbox release notes, for the release that added a board, an SDK version, or a capture card workflow.
3. **Answer from those pages and the facts below.**
   - **Supported:** say so and name the release that added it. Where the user's release is older, say which release they need.
   - **Not on the list:** say the board is not supported by the support package. Name the page by its title, **Supported Boards**, and give its link. Do not give connection steps or workarounds that pretend it works.
   - **The pages don't say:** say so, and point to the pages. Never guess.
   - **Every answer ends with** the page title **Supported Boards** and its link (`https://www.mathworks.com/help/radar/ug/supported-boards-ti-mmwave.html`, or the same page under `help/releases/<release>/`), and the release the workflow needs (from the rules below: `dca1000` R2024b, `mmWaveRadar` R2023b, AWR2944EVM R2026b). Give the link even when the live fetch fails.
4. **Firmware and SDK questions:** the firmware that hardware setup (`mmWaveRadarSetup`) flashes matches the support package for that release. Point to hardware setup to flash it rather than a separately downloaded SDK.

## Rules

| Rule | Source |
|---|---|
| Never freeze a board or SDK list in the answer; fetch it for the user's release. | Skill convention: fetch official steps live |
| A board outside the Supported Boards page is not supported by the support package, even if TI's own tools support it (for example the AWR2243BOOST). | Supported Boards page |
| The IWRL6432BOOST ES2.0 board works with the L-SDK 05.05.03 firmware that hardware setup (`mmWaveRadarSetup`) flashes. Say it comes from the support package's own firmware: the Supported Boards page and the release notes list the board, not the L-SDK version. | Radar Toolbox support package firmware |
| An IWRL6432BOOST ES2.0 board uses the support package's `iwrl6432es2_*.cfg` files (an ES1 board uses `iwrl6432_*.cfg`); name them in the answer. | Radar Toolbox support package configuration files |
| AWR2944EVM support (detections and DCA1000 IQ capture) starts in R2026b. | Radar Toolbox release notes |
| DCA1000 capture (`dca1000`) needs R2024b or later; `mmWaveRadar` needs R2023b or later. | Radar Toolbox release notes |
| The support package is supported on 64-bit Windows only; it can't be installed on Linux or macOS. Connecting the board, the DCA1000 capture card, hardware setup, and reading recordings with `dca1000FileReader` all need a Windows computer with the support package installed. | Radar Toolbox support package |
| Subframe (advanced frame) `.cfg` files, `advFrameCfg` and `subFrameCfg`, work only on mmWave SDK 3.6 boards. The low-power (L-SDK) firmware has no subframe support, and MATLAB does not support subframes on MCU+ SDK boards (AWR2944 family). The documentation for the user's release lists the boards. | Radar Toolbox documentation |

----
Copyright 2026 The MathWorks, Inc.
----

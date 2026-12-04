# Check the Board's Switches, Reset, and Power

A board's rows apply only when the installed support package lists that board (check with `support-questions.md`).

Use this when Flash Binary fails or hangs, or a flashed board will not answer in MATLAB, and the switches may be set for the wrong mode. Ask only the questions below, one area at a time, each as a choice with its answers as options ("Interaction tiers" in domain-diagnostics.md), and stop at the first mismatch. Then pass the answers to `evaluateBoardSetupAnswers` and relay its findings.

## Questions to ask

**Board ports present but no answer to `version` (`BoardNotResponding`):** the board is powered, so skip the power question and start with the switches (question 3), then the reset. A board left in flashing mode behaves exactly like this. If the switches are right and a reset or power cycle did not bring an answer, suggest re-flashing the board through `mmWaveRadarSetup` (Flash Binary), then setting it back for functional mode with a reset (measured on hardware: a silent AWR6843ISK answered again after a re-flash).

1. **Mode:** are you flashing firmware in `mmWaveRadarSetup` (`Mode="Flash"`) or connecting from MATLAB (`Mode="Run"`)?
2. **Power:** is the board's power LED on (`PowerLED`)? For boards that need a supply besides USB, is it connected (`ExternalSupply`)?
3. **Switches:** ask for the positions of the switches or jumpers in the "Change" and "Keep" columns, using the names printed on the board, for example `Switches="S1.1=ON, S1.3=ON"` or `Switches="J17 closed, J20 closed"`. A jumper is closed when a shunt is on it.
4. **Reset:** did you press the reset button, or power-cycle the board, after you last changed the switches? (`ResetAfterSOPChange`)
5. **USB port (boards with more than one):** which USB connector is the cable in? (`USBPort`, as printed, for example `"J5"` or `"FTDI_USB"`)

Ask the user to read and change switches only while the board is not flashing. A switch change or a reset is asked as *Done / Not yet / I can't find it*.

**If the user is confused** (they can't tell which switch is which, the labels don't match the table, or the steps don't make sense to them), suggest they open `mmWaveRadarSetup` and follow its 'Enable Flashing Mode : Set the switches' or 'Enable Functional Mode : Set the switches' screen and the reset screen after it. These screens show a diagram of their own board with each switch position. The user runs it; open it for them only after a yes. Pass `Unsure=true` so the report carries the same suggestion.

## Reading the board from a photo

When the user sends a photo of the board (or you ask for one because they can't read the switches):

1. **Read only what you can see clearly:** the switch or jumper positions in the "Change" and "Keep" columns, the power LED, and the USB connector the cable is in. Leave out anything hidden by glare, angle or focus; never fill it in from what the mode needs.
2. **Show the reading back first:** call `evaluateBoardSetupAnswers(BoardName=..., Mode=..., Switches=..., PowerLED=..., USBPort=..., ReadingSource="Photo")`. It returns only `PhotoReadingNotConfirmed`, with the reading in its Summary. Relay it with the mode those positions would mean (for example "this reading is the flashing position"), ask the user to confirm or correct it (as a choice), and ask them for any position you could not read. Give no switch advice yet.
3. **After the user confirms or corrects it,** call again with the confirmed values and `ReadingConfirmed=true`, plus the reset answer (a photo can't show whether the board was reset). Relay the findings as for spoken answers.

Never tell the user to change a switch based on an unconfirmed reading. A photo doesn't replace the reset question.

## Settings per board

"Change" gives the position for flashing / functional mode. "Keep" lists the controls that stay the same in both modes. SOP names in brackets are the boot-mode lines each control sets; the user reads the printed name.

| Boards | Change (flashing / functional) | Keep in both modes | Reset button | Power |
|---|---|---|---|---|
| AWR6843ISK, IWR6843ISK | S1.1 (SOP2) ON / OFF | S1.2 (SOP1) OFF, S1.3 (SOP0) ON, S1.4 ON, S1.5 OFF | S2 | USB only through micro-USB port J5 (board revision C or later) |
| AWR6843AOPEVM, IWR6843AOPEVM | S3 (SOP2) ON / OFF | S1.1 OFF, S1.3 (SOP0) OFF, S1.4 (SOP1) OFF, S2.1 OFF | RST_SW (named NRST on the setup screens) | USB only through the micro-USB port at the antenna end (J1) |
| AWR1843AOPEVM | S3 (SOP2) ON / OFF | S1.1 OFF, S1.3 (SOP0) OFF, S1.4 (SOP1) OFF, S2.1 OFF | RST_SW (named NRST on the setup screens) | USB through micro-USB port J1 (a 5 V power supply on the barrel jack is optional) |
| AWR1642BOOST, IWR1642BOOST | SOP2 (P3) closed / open | SOP1 (P2) open, SOP0 (P4) closed | NRST (SW2) | USB plus a 5 V, 2.5 A supply on the barrel jack; the supply is required, USB alone is not enough |
| AWR1843BOOST, IWR1843BOOST | SOP2 ON / OFF | SOP1 OFF, SOP0 ON | SW2 (NRST) | USB plus a 5 V supply rated 2.5 A or more on the barrel jack (hardware setup asks for 5 V, 3 A) |
| AWR2944EVM | J17 (SOP2) closed / open | J18 (SOP1) open, J20 (SOP0) closed | SW1 (NRST) | A 12 V supply rated 2.5 A or more on the barrel jack J12, plus USB (XDS_USB, at the right edge next to the power jack) for setup |
| AWR2944PEVM-P, AWR2944PEVM-ECO, AWR2944PEVM-LC | J17 (SOP2) closed / open | J18 (SOP1) open, J20 (SOP0) closed | SW1 (NRST) | A 12 V supply rated 2.5 A or more on the barrel jack J12, plus USB (XDS_USB, at the right edge next to the power jack) for setup |
| AWR2E44PEVM-P, AWR2E44PEVM-ECO, AWR2E44PEVM-LC | J17 (SOP2) closed / open | J18 (SOP1) open, J20 (SOP0) closed | SW1 (NRST) | A 12 V supply rated 2.5 A or more on the barrel jack J12, plus USB (XDS_USB, at the right edge next to the power jack) for setup |
| IWRL6432BOOST, IWRL6432BOOST ES1, AWRL6432BOOST | S1.1 (SOP0) OFF / ON | S1.2 (SOP1) OFF, S1.3 OFF, S1.4 OFF, S1.5 ON, S1.6 OFF | S2 (RESET_SW) | USB through micro-USB port J5 (a 5 V power supply on J7 is optional) |

## Where to look, LEDs, and board rules

| Boards | Where the controls are | Reset LED | Power LED | Board rules |
|---|---|---|---|---|
| AWR6843ISK, IWR6843ISK | S1 is a 6-position DIP switch with ON printed on the switch body. | Green LED D5 next to S3 cycles off and on | D6 (green, indicates 5 V power) | — |
| AWR6843AOPEVM, IWR6843AOPEVM | S3 is a slide switch on the back of the antenna board (up is ON). S1 and S2 are DIP switches on the breakaway board. | RST_LED cycles off and on | 5V_LED, next to J1 | S1.3 sets SOP0 using inverted logic (OFF sets SOP0 high). Keep S1.3 OFF in both modes; change only S3. Leave the S1 and S2 DIP switches set to all OFF, as shown on the hardware setup screens. Connect power and data to the micro-USB port at the antenna end (J1), not the port on the breakaway board (J5). |
| AWR1843AOPEVM | S3 is a slide switch near the top-left corner of the antenna board (also labeled SOP2). S1 and S2 are DIP switches. | RST_LED cycles off and on | 5V_LED, next to J1 | S1.3 sets SOP0 using inverted logic (OFF sets SOP0 high). Keep S1.3 OFF in both modes; change only S3. Leave the S1 and S2 DIP switches set to all OFF, as shown on the hardware setup screens. |
| AWR1642BOOST, IWR1642BOOST | Three jumpers labeled SOP2, SOP1, and SOP0 (headers P3, P2, and P4). A closed jumper means a shunt is installed. | NRST LED (DS4) cycles off and on | DS2 (labeled 5V) | — |
| AWR1843BOOST, IWR1843BOOST | S1 is a 3-position DIP switch with levers labeled SOP2, SOP1, and SOP0. With the board oriented upright as shown in the TI user guide, ON is up. | NRST LED cycles off and on | LED labeled PWR | — |
| AWR2944EVM | Jumpers along the bottom edge labeled J17, J18, and J20 (also SOP2, SOP1, and SOP0). A closed jumper means a shunt is installed. | Yellow NRST LED D13 cycles off and on | Green LED D12 (indicates 12 V input) | If a computer drives the board's FTDI USB port, it can override the jumper settings. |
| AWR2944PEVM-P, AWR2944PEVM-ECO, AWR2944PEVM-LC | The board is labeled XA2944P. Jumpers J17, J18, and J20 are also labeled SOP2, SOP1, and SOP0; a closed jumper means a shunt is installed. | Yellow NRST LED D13 cycles off and on | Green LED D12 (indicates 12 V input) | If a computer drives the board's FTDI USB port, it can override the jumper settings. |
| AWR2E44PEVM-P, AWR2E44PEVM-ECO, AWR2E44PEVM-LC | Jumpers J17, J18, and J20 are also labeled SOP2, SOP1, and SOP0. A closed jumper means a shunt is installed. | Yellow NRST LED D13 cycles off and on | Green LED D12 (indicates 12 V input); green LED D16 also turns on | If a computer drives the board's FTDI USB port, it can override the jumper settings. The variant (P, ECO, or LC) is printed on the radar sensor package rather than on the board. Read the variant from the chip marking. |
| IWRL6432BOOST, IWRL6432BOOST ES1, AWRL6432BOOST | S1 is a 6-position DIP switch. | RESET_LED D5 near power jack J7 cycles off and on | D6 (labeled 5V_LED) | In low-power mode, reset the board before creating the mmWaveRadar object, and reset it again before creating the object after a release. |

## Rules for every board

| Rule | Cite to the user |
|---|---|
| **A reset is required after every switch or jumper change.** The board reads its switches only at start-up or reset, so until the reset button is pressed (or the board is power-cycled) it stays in its old mode. Say this every time you tell the user to change a switch. | MathWorks, "Troubleshooting Flash Binary Issues" ("resetting the board to latch the switch positions"); TI SWRU596 section 6.2. Measured on hardware (AWR2944EVM): with J17 closed but no reset the board still answered `version` and sent no XMODEM handshake; after SW1 it answered nothing but sent the bootloader's `C` about every 3 s |
| Change switches only with the board powered off or idle, never while Flash Binary is running. | MathWorks, "Troubleshooting Flash Binary Issues" |
| A hung Flash Binary: press Ctrl+C in MATLAB, relaunch `mmWaveRadarSetup`, then repeat the switch and reset steps. | MathWorks, "Troubleshooting Flash Binary Issues" |
| On boards that need a supply, connect it, then press the reset button once. | — |
| On boards with more than one USB connector, plug into the one hardware setup uses (AOP boards: J1 at the antenna end, not J5; AWR2944-family boards: XDS_USB, not FTDI_USB). | — |
| If the user is unsure which switch is which, use the switch pictures on the `mmWaveRadarSetup` screens. | — |
| Power off a connected DCA1000 before Flash Binary; a powered capture card can make flashing fail at random. | — |
| A board left in flashing mode looks normal in Device Manager and passes the port checks, but does not answer `version` (on the AWR2944EVM the reply is only the bootloader's `C`, which the online check reports as a Confirmed `BoardInFlashingMode`). When the board does not respond in MATLAB, check the switches for functional mode first, then reset (see "How the board answers in each mode" in domain-diagnostics.md). | — |

**Boards not listed:** any other board returns `BoardNotInChecklist`. Point the user to the `mmWaveRadarSetup` screen images and the board's TI user guide, and never guess.

## Findings

| Finding | Meaning |
|---|---|
| `SOPWrongForMode` (Confirmed) | The switch that changes between modes is set for the other mode. Set it as the table shows, then reset. |
| `FixedSwitchWrong` (Confirmed) | A switch that stays the same in both modes is in the wrong position. On AOP boards this includes turning S1.3 (SOP0) ON. |
| `SOPSettingUnrecognized` (Likely) | A position wasn't ON/OFF or closed/open. Compare with the setup-screen image. |
| `ResetNeededAfterSOPChange` (Confirmed) | The switches were changed without a reset, so the board is still in its old mode. A reset is required. |
| `NoPowerLED` (Confirmed) | The board isn't powered. Check the supply for that board. |
| `PowerSupplyNeeded` (Confirmed) | The board needs a supply besides USB, and none is connected. |
| `WrongUSBPort` (Confirmed or Likely) | The cable is in a USB connector hardware setup doesn't use (for example J5 on an AOP board). Move it, reset, and look for the COM ports again. |
| `PhotoReadingNotConfirmed` (Informational) | A reading from the user's photo, shown back for them to confirm or correct. Nothing is checked or advised until they do. |
| `SOPMatchesMode` / `BoardNotInChecklist` (Informational) | The settings match, or the board isn't in this table (point to its user guide). |

----
Copyright 2026 The MathWorks, Inc.
----

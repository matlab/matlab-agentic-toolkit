# Debugging Workflow

Systematic hardware fault isolation when peripherals don't respond despite
error-free MATLAB code. Follow the decision tree below — each step rules out a
specific failure mode before escalating. **Do not repeat a step that already
passed.**

### Prerequisite: Validate the Board

Verify the board is in the Supported Boards list (see SKILL.md). If not, **exit the skill** — inform the user that the MATLAB
Support Package for Arduino Hardware does not support this board. Do not list the supported boards and do not
proceed with debugging. General electronics advice is fine after that; don't
run the MATLAB diagnostic steps below.

### Prerequisite: Confirm Code is Error-Free

Before starting hardware debugging, verify:
1. The MATLAB code executes without error (no red text, no exceptions)
2. The `arduino` object exists and is connected. If there is no `arduino`
   object in the workspace, ask the user to confirm their connection (in the
   same reply as the first diagnostic step) or hand off to
   `matlab-connect-arduino`. Don't assume it's connected, and never open a new
   connection yourself.
3. The command completes (e.g., `writeDigitalPin` returns without error)

If any of these fail, this is a code issue — hand off to `matlab-debug-code`.

### Step 1: Load Board-Specific Guidance

Run `getBoardWiringInfo('<Board>')` for the board's pins and gotchas, then load
the guide it names (`references/boards/<family>.md`). Read the **Debugging** sections for:
- Pin constraints (which pins are valid for analog reads, which are input-only)
- Common hardware faults and their symptoms
- Board-specific diagnostic hints

### Step 2: Diagnostic Decision Tree

Follow these steps in order. Stop as soon as the fault is identified.

**CRITICAL: One step at a time.** Present ONE diagnostic step, then ask the
user what they observed. Do NOT list all steps at once or give a full checklist.
The user's physical observation determines the next step. Example flow:
"Try this: [one command]. What happened — did the LED light up?" Then wait.
Only after the user responds, decide the next action.

**I2C/SPI fast path:** If the symptom is "bus scan returns nothing" or "device
not detected" on I2C or SPI, skip Steps 2a–2d (they test GPIO outputs, not bus
communication) and go directly to **Step 2e** (check bus lines) and **Step 2f**
(isolate devices). For multi-device buses, always suggest disconnecting all
devices except one and scanning again — this is the single most effective
diagnostic for bus issues.

**Step 2a — Test the built-in indicator.**
Use the board's built-in LED pin from its board guide; it isn't always D13
(MKR boards differ, and some boards have no user LED; then skip to 2b). Write
HIGH to it. If it doesn't light even though the write returned without error,
MATLAB is talking to the board: check that you used this board's LED pin
before anything else. Suspect the connection only when the write itself errors
or hangs; then ask the user to re-run their connection code
(`matlab-connect-arduino`). Don't reconnect yourself.

```matlab
% TEMPLATE — substitute <builtinLED> with the board's built-in LED pin
writeDigitalPin(a, '<builtinLED>', 1);
pause(1);
writeDigitalPin(a, '<builtinLED>', 0);
```

**Pins already in use.** MATLAB reserves a pin once a `device` (I2C, SPI,
serial) or `servo` object uses it. Reading or writing that pin directly then
fails with a reserved-pin error, and testing a pin first can make the user's
later `device` call fail the same way. Before testing such a pin, ask the user
to `clear` those objects (or run `configurePin(a, '<pin>', 'Unset')`), and
remind them to recreate the objects afterwards.

**Step 2b — Test the target pin with a known load.** ALWAYS suggest this step
explicitly. Ask the user to connect a known-good LED (with resistor) to the
target pin and write HIGH. Example instruction: "Connect an LED + 220Ω resistor
between pin D9 and GND, then run `writeDigitalPin(a, 'D9', 1)`. Does the LED
light up?" If yes, the pin works — the issue is the original component or its
wiring. This is critical for servo/motor debugging where the component itself
needs more current than a simple LED.

**Step 2c — Test the component independently.** ALWAYS suggest this step
explicitly. Ask the user to bypass the GPIO entirely and connect the component
directly between the power rail and ground. Example instruction: "Connect your
LED directly between 3.3V and GND (through a 220Ω resistor), bypassing the
board pin entirely. Does it light up? If not, the LED itself is dead — replace
it." **This step must appear within the first 3–4 steps, not last.**

**Step 2d — Measure voltage.**
Read the voltage on the target pin (if the pin supports analog read — check
board-specific pin constraints first):

```matlab
% TEMPLATE — substitute <pin> with the target pin name
v = readVoltage(a, '<pin>');
fprintf('Voltage on %s: %.2f V\n', '<pin>', v);
```

If `readVoltage` is not valid for this pin (check the board family guide),
use `readDigitalPin` instead and report HIGH/LOW state.

**Step 2e — Check bus lines (I2C/SPI only). FIRST step for bus issues.**
For I2C or SPI buses where the device is not detected, **always** read the line
states as the first diagnostic action:

```matlab
% TEMPLATE — substitute <SDA_pin> and <SCL_pin> with board-specific I2C pins
sdaState = readDigitalPin(a, '<SDA_pin>');
sclState = readDigitalPin(a, '<SCL_pin>');
fprintf('SDA: %d, SCL: %d\n', sdaState, sclState);
```

Both should read HIGH (idle). If either is LOW, a device may be pulling the
bus down — proceed to component isolation. This step rules out electrical bus
faults before checking individual devices.

**Step 2f — Isolate components (multi-device only). REQUIRED for shared buses.**
If multiple devices share a bus, **always** ask the user to disconnect all
except one. Scan again. Swap which device is connected. This is the single most
effective diagnostic for multi-device bus issues — never skip it.

> "Disconnect all I2C devices except one, then run the scan again. If it's
> found, reconnect the second device. This isolates which device or connection
> is the problem."

**Step 2g — Test component on a different pin/board.**
If all previous steps pass, the issue may be pin-specific. Try a different
GPIO pin or a different board entirely.

### Step 3: Report Findings

After diagnosis, report:
1. What the fault was (dead component, wrong pin, bus conflict, wiring error)
2. The fix (replace component, move wire, use correct pin)
3. Optionally, offer to generate a wiring diagram showing the correct
   connections — this is the debugging → wiring handoff

### Escalation Rules

- **After 2 software-side retries** (reconfigure pin, change code), suggest a
  physical check. Do not keep retrying software fixes indefinitely.
- **Never repeat the same checklist.** Each diagnostic step is tried once. If
  it passes, move to the next step. If it fails, that's the diagnosis.
- **Board-specific pin constraints are mandatory.** Before suggesting
  `readVoltage` on any pin, check the board family guide for valid analog pins.
  Before suggesting a pin for testing, check it's not restricted (boot pin,
  flash pin, input-only).

## Conventions

- **Code-first gate** — confirm MATLAB code runs without error before starting hardware debugging. If there's a code error, hand off to `matlab-debug-code`
- **Decision tree, not checklist** — follow the escalation path (built-in LED → target pin → component isolation → voltage → bus lines → device isolation). Each step once; never repeat
- **Component isolation early** — testing the component directly (e.g., LED between 3.3V and GND) must appear within the first 3–4 steps, not last
- **Board-specific constraints mandatory** — before any `readVoltage` or pin suggestion, check the board family guide for valid pins and restrictions
- **One step at a time** — after every diagnostic action (running a command via MCP, asking the user to move a wire, starting a motor), stop and ask the user what they observed. Do not chain multiple diagnostic steps or escalate to the next hypothesis in the same turn. The user's physical observation is the data — wait for it before deciding the next action
- **Don't claim hardware works without physical confirmation** — a command completing without error (e.g., `start(dcm)` returns) only confirms the software side. Never state that hardware is working until the user confirms the physical result (motor spins, LED lights, sensor reads). Say "the command succeeded — did the motor start spinning?" not "the motor is running"
- **Debugging → wiring handoff** — when debugging identifies a wiring issue, offer to generate a corrected wiring diagram

## Common Mistakes

| Mistake | Why It's Wrong | Correct Approach |
|---------|---------------|-----------------|
| Put component isolation test last | Fastest way to rule out a dead part — should be step 2–3 | Test the component directly between power and ground early in the diagnostic |
| Repeat the same checklist | User loses trust after seeing the same advice 3 times | Each step tried once; if it passes, escalate to the next |
| Use `readVoltage` on protocol pins without checking | A4/A5 on Nano33BLE are I2C-dedicated, not valid analog inputs | Check the board family guide for valid analog pins before suggesting `readVoltage` |
| Skip bus-line check for I2C not-detected | Can't tell if the bus is electrically faulty without reading SDA/SCL states | Read SDA/SCL via `readDigitalPin` as the first I2C diagnostic — both should be HIGH |
| Skip "disconnect one device" for multi-device I2C | Can't tell which device is faulty when both are connected | Always suggest isolating devices one at a time on shared buses |
| Follow GPIO steps (2a–2d) for I2C bus issues | Built-in LED and pin tests don't diagnose bus communication problems | Use the I2C fast path: jump to Step 2e (bus lines) and 2f (isolate devices) |
| Skip Step 2b (pin test with known load) for servos/motors | Servo not moving could be the pin, the servo, or the power — test the pin first | Always suggest testing the pin with a simple LED before concluding the servo is faulty |
| Give full diagnostic checklist in one response | User can't observe hardware between steps; first observation may already diagnose the fault | Present ONE step, ask what happened, then decide next action |
| Speculate about pin electrical characteristics | Incorrect guesses (e.g., "analog pins have lower drive strength") mislead beginners | Rely on board family guide for correct specs |
| Start hardware debugging when code has errors | MATLAB error may be root cause | Confirm code runs error-free first; hand off to `matlab-debug-code` |
| Probe ports or call `arduino()` to identify or reach the board | Hardware is exclusive-access; probing can grab or reflash the user's board, or find a different one | Use the board the user named; if no `arduino` object exists, ask or hand off to `matlab-connect-arduino` |
| Debug an unsupported board without validating | All advice will be wrong | Check the Supported Boards list first |
| Chain multiple diagnostic steps without waiting | User can't observe hardware between steps; first observation may already diagnose the fault | Run one diagnostic command, ask what the user observed, stop. Let their answer guide the next step |
| Claim hardware is working because the command succeeded | `start(dcm)` returning without error only confirms software — the motor may not have moved | State what was confirmed (command succeeded) and ask the user to verify the physical result |

----

Copyright 2026 The MathWorks, Inc.

----

# Raspberry Pi Pico Family — Board-Specific Guidance

## Supported Boards

| Board | Voltage | Pin Map | Notes |
|-------|---------|---------|-------|
| Raspberry Pi Pico | 3.3V | `raspberrypipico.json` | RP2040, 20 pins per side, built-in LED on internal pin D25 |
| Raspberry Pi Pico W | 3.3V | `raspberrypipicow.json` | Same header as Pico; WiFi chip owns the LED (internal pin D32) |

Both boards share an identical 40-pin header layout.

## Orientation

**Breadboard layout:** board straddles the center channel with the **USB end on
the left**. The headers are 0.7" apart, so the GP0–GP15 header sits in row c
(GP0 at the USB end) and the VBUS–GP16 header in row h (VBUS at the USB end);
the board covers the rows between, and wires go in the free holes outside it. Count from whichever end is
closer: "1st from USB" for VBUS, "1st from far end" for GP15 and GP16.

## Voltage Warnings

Pico is **3.3V logic only**. Standard warnings:
- "Raspberry Pi Pico is 3.3V logic. Do NOT connect 5V to any GP pin — it will
  permanently damage the board."
- "VBUS is 5V from USB — use it only for 5V peripherals such as servos, never
  wire it to a GP pin."

Power pins:
- **VBUS** — 5V straight from USB (only live when USB is connected). Use for
  servos and 5V modules.
- **VSYS** — the board's main power input (1.8–5.5V); on USB it is VBUS through
  a diode. Leave it unconnected when USB powered, and power 5V parts from VBUS.
- **3V3** — regulated 3.3V output. Keep total load under ~300mA.
- **3V3_EN** and **RUN** — control pins, NOT power. Never wire peripherals to
  them: grounding 3V3_EN turns off the 3.3V rail; grounding RUN resets the board.
- **ADC_VREF** / **AGND** — analog reference and analog ground; only for
  precision ADC work.

## Pin Naming

**The silkscreen and the pin map use `GPn`, but MATLAB uses `Dn`.** The
`arduino` object rejects `'GP15'` — pin names must start with `D` or `A`.

| Context | Name for GPIO 15 |
|---------|------------------|
| Board silkscreen, pin map JSON, `boardPin` in diagram specs | `GP15` |
| MATLAB code (`writeDigitalPin`, `servo`, `readVoltage`, …) | `'D15'` |

Analog inputs GP26–GP28 are addressed as `'D26'`, `'D27'`, `'D28'` in MATLAB
(the board has no `A`-prefixed terminals). Always tell the user both names:
"GP15 on the board, `'D15'` in MATLAB."

Ground pins in the pin map are `GND_L1`–`GND_L4` (left side, rows 3, 8, 13, 18)
and `GND_R1`–`GND_R3` (right side, rows 3, 13, 18). Pick the one physically
closest to the signal pin.

Default protocol pins (from the MATLAB resource manager):

| Protocol | Pins (board name) | MATLAB name |
|----------|------------------|-------------|
| I2C bus 0 | GP4 (SDA), GP5 (SCL) | `D4`, `D5` |
| I2C bus 1 | GP26 (SDA), GP27 (SCL) | `D26`, `D27` |
| SPI | GP16 (SDI), GP17 (CS), GP18 (SCK), GP19 (SDO) | `D16`–`D19` |
| Serial (`SerialPort` 2 only) | GP8 (TX), GP9 (RX) | `D8`, `D9` |

Always read `fixedPins` from the pin map for diagrams — never hardcode them.

## Example: Single Servo

```matlab
peripherals = struct( ...
    'name', {'SG90 Servo'}, ...
    'connections', {struct( ...
        'peripheralPin', {'SIG', 'VCC', 'GND'}, ...
        'boardPin', {'GP15', 'VBUS', 'GND_L4'}, ...
        'role', {'pwm', 'power', 'ground'}, ...
        'label', {'SIGNAL', 'POWER', 'GROUND'})});
htmlPath = generateBreadboardDiagram('RaspberryPiPico', peripherals, ...
    'warnings', {'Pico is 3.3V logic. Servo power comes from VBUS (5V USB), never a GP pin.'}, ...
    'railPairs', 1);

% Matching MATLAB code — note D15, not GP15
a = arduino('COM5', 'RaspberryPiPico', 'Libraries', 'Servo');
s = servo(a, 'D15');
writePosition(s, 0.5);
```

## Example: Single I2C Sensor

```matlab
peripherals = struct( ...
    'name', {'BMP280 Sensor'}, ...
    'connections', {struct( ...
        'peripheralPin', {'VCC', 'GND', 'SDA', 'SCL'}, ...
        'boardPin', {'3V3', 'GND_L2', 'GP4', 'GP5'}, ...
        'role', {'power', 'ground', 'i2c-sda', 'i2c-scl'}, ...
        'label', {'POWER', 'GROUND', 'I2C DATA', 'I2C CLOCK'})});
htmlPath = generateBreadboardDiagram('RaspberryPiPico', peripherals, ...
    'warnings', {'Pico is 3.3V logic. Do NOT connect 5V to any GP pin.'}, ...
    'railPairs', 1);
```

## Common Gotchas

| Issue | Detail |
|-------|--------|
| `GP` pin names in MATLAB | `servo(a, 'GP15')` errors. Use `'D15'`. Diagrams use `GP15`; code uses `D15`. |
| No `A0`–`A2` | Analog input is `'D26'`–`'D28'` only. Other pins cannot `readVoltage`. |
| Built-in LED is not on the header | Pico: internal pin `D25`; Pico W: internal pin `D32`. Both support digital output only. |
| GP23–GP25, GP29 not on header | Pico: power-save, VBUS sense, user LED, VSYS sense. Pico W: they run the wireless chip (power, SPI data/CS/clock). Not available for peripherals. |
| 3V3_EN / RUN look like power pins | They are control inputs — wiring them to GND shuts off 3.3V or resets the board. |
| Servo powered from 3V3 | Servos stall or brown out the board. Use VBUS (5V); for large servos or several servos use an external 5–6V supply with a shared ground. |
| Serial on GP0/GP1 | MATLAB's serial device uses GP8 (TX) / GP9 (RX), not GP0/GP1, and only as `device(a, 'SerialPort', 2, ...)`. |

---

## Debugging: Pin Constraints

| Constraint | Pins Affected | Impact on Debugging |
|-----------|---------------|---------------------|
| Valid analog | GP26, GP27, GP28 (`D26`–`D28`) | Only these support `readVoltage`. On any other pin, use `readDigitalPin`. |
| Not on header | GP23, GP24, GP25, GP29 | Never suggest these for a test wire — they are not physically accessible. |
| Built-in LED | `D25` (Pico), `D32` (Pico W) | Digital output only; cannot be used for PWM, servo, or input. |
| I2C | GP4/GP5 (bus 0), GP26/GP27 (bus 1) | If a sensor is on GP26/GP27 the user must select I2C bus 1, and those pins are then unavailable for analog reads. |
| SPI | GP16–GP19 | Reserved when SPI is in use; pick other pins for test loads. |
| Control pins | 3V3_EN, RUN | A wire to GND here makes the board appear dead or reset repeatedly. |
| Not 5V tolerant | All GP pins | A 5V signal on any GP pin can permanently damage it — check before suggesting a pin swap. |

## Debugging: Common Hardware Faults

| Symptom | Likely Cause | First Diagnostic Step |
|---------|-------------|----------------------|
| Error "invalid pin" for `'GP15'` | MATLAB pin naming | Code issue, not hardware — use `'D15'` (hand off if other code errors remain) |
| LED doesn't light | Wrong pin row (off-by-one near a GND pin), LED reversed, no resistor | Test built-in LED (`D25`/`D32`), then move the LED to a known pin |
| Servo doesn't move or jitters | Powered from 3V3, or VBUS unpowered (board on external supply), or signal on a non-header pin | Confirm red wire is on VBUS (row 1, right side, next to USB) and board is USB-connected |
| Board resets when servo moves | Servo current spike browning out the 3.3V rail | Move servo power to an external 5V supply, share GND with the Pico |
| I2C scan returns empty | Wrong bus number for GP26/GP27, SDA/SCL swapped, sensor on 5V | Check which bus the pins belong to; read SDA/SCL with `readDigitalPin` |
| `readVoltage` errors | Pin is not GP26–GP28 | Move analog signal to GP26, GP27, or GP28 |
| Board disappears from COM port | Wire on RUN or 3V3_EN, or short between 3V3 and GND | Disconnect all wires from the right-side control pins and power-cycle |

## Debugging: Diagnostic Hints

- **Built-in LED:** Pico uses internal pin `D25`; Pico W uses `D32` (driven
  through the WiFi chip). Sanity check: `writeDigitalPin(a, 'D25', 1)` (Pico)
  or `writeDigitalPin(a, 'D32', 1)` (Pico W).
- **I2C buses:** Bus 0 is GP4/GP5, bus 1 is GP26/GP27. Most breakout modules
  include pull-ups; bare sensors need external 4.7kΩ pull-ups to 3V3.
- **3.3V only:** No GP pin is 5V tolerant. Use a level shifter for 5V sensors.
- **Power budget:** VBUS supplies whatever the USB port provides (typically
  500mA). The 3V3 regulator should stay under ~300mA total.
- **Counting errors:** Ground pins sit every 5th row (rows 3, 8, 13, 18), which
  makes off-by-one wiring easy. Ask the user to count from the USB end and
  read the silkscreen label next to the wire.

----

Copyright 2026 The MathWorks, Inc.

----

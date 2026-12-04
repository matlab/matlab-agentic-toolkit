# ESP32 Family — Board-Specific Guidance

## Supported Boards

| Board | Chip | Voltage | Pin Map | Power pins | Built-in LED |
|-------|------|---------|---------|-----------|--------------|
| ESP32-WROOM DevKit V1 | ESP32 | 3.3V | `esp32wroomdevkitv1.json` | `3V3`, `VIN` (USB 5V), `GND` | D2 |
| ESP32-WROOM DevKit C | ESP32 | 3.3V | `esp32wroomdevkitc.json` | `3V3`, `5V` (USB), `GND` | none (power LED only) |
| ESP32-S3 DevKit M | ESP32-S3 | 3.3V | `esp32s3devkitm.json` | `3V3`, `5V` (USB), `GND` | RGB LED on D48 (addressable; `writeDigitalPin` won't light it) |

**Board names:** `arduino()` uses the support package's hyphenated names
(`ESP32-WROOM-DevKitV1`, `ESP32-WROOM-DevKitC`, `ESP32-S3-DevKitM`);
`generateBreadboardDiagram` uses the registry keys without hyphens
(`ESP32WROOMDevKitV1`, `ESP32WROOMDevKitC`, `ESP32S3DevKitM`).

## Orientation

These boards are too wide to straddle one breadboard with free holes on both
sides (the DevKit C and S3 DevKit M headers are 1.0" apart). The diagram puts
the board **below the breadboard**, antenna end on the left, and every pin
connects with a **female-to-male jumper**. Count along a header: "on the
EN–VIN header, 3rd from USB". Never tell the user to push the board into the
breadboard.

## Voltage Warnings

All three are **3.3V logic only**. Standard warning:
"ESP32 is 3.3V logic. Do NOT connect 5V to any GPIO pin — it will permanently
damage the ESP32."

## Pin Naming

MATLAB names ESP32 GPIO pins with a `D` prefix (`GPIO21` → `D21`). Use the
pins the board sheet lists; the boards break out different GPIOs.

### ESP32-WROOM vs ESP32-S3 protocol pins

| Protocol | ESP32-WROOM (V1/C) | ESP32-S3 (DevKitM) |
|----------|-------------------|---------------------|
| I2C SDA  | D21               | D8                  |
| I2C SCL  | D22               | D9                  |
| SPI SDO  | D23               | D11                 |
| SPI SDI  | D19               | D13                 |
| SPI SCK  | D18               | D12                 |
| Serial TX | D17 (`SerialPort` 2) | none (no MATLAB serial device) |
| Serial RX | D16 (`SerialPort` 2) | none (no MATLAB serial device) |

Always read `fixedPins` from the pin map — never hardcode protocol pins.

MATLAB's serial device on the ESP32-WROOM uses only `SerialPort` 2 (D17/D16):
`device(a, 'SerialPort', 2, ...)`. The pins silkscreened TX/RX (D1/D3) are the
USB console that carries the MATLAB connection — never wire a serial
peripheral to them. The ESP32-S3 has no MATLAB serial device —
`device(a, 'SerialPort', ...)` is rejected for every port — and its TX/RX pins
(D43/D44) are the USB console.

## Example: I2C Sensor + Resistor + LED

```matlab
peripherals = struct( ...
    'name', {'BMP280 Sensor', '330 Ohm Resistor', 'LED'}, ...
    'connections', { ...
        struct('peripheralPin', {'VCC','GND','SCL','SDA'}, ...
            'boardPin', {'3V3','GND','D22','D21'}, ...
            'role', {'power','ground','i2c-scl','i2c-sda'}, ...
            'label', {'POWER','GROUND','I2C CLOCK','I2C DATA'}), ...
        struct('peripheralPin', {'Leg 1','Leg 2'}, ...
            'boardPin', {'D4','~'}, ...
            'role', {'signal','bridge'}, ...
            'label', {'FROM D4','TO LED'}), ...
        struct('peripheralPin', {'Anode (+)','Cathode (-)'}, ...
            'boardPin', {'~','GND'}, ...
            'role', {'bridge','ground'}, ...
            'label', {'FROM RESISTOR','GROUND'})});
htmlPath = generateBreadboardDiagram('ESP32WROOMDevKitV1', peripherals, ...
    'warnings', {'ESP32 is 3.3V logic.'}, 'railPairs', 1);
```

## Example: I2C Sensor on the ESP32-S3

```matlab
peripherals = struct( ...
    'name', {'BMP280 Sensor'}, ...
    'connections', {struct( ...
        'peripheralPin', {'VCC', 'GND', 'SCL', 'SDA'}, ...
        'boardPin', {'3V3', 'GND', 'D9', 'D8'}, ...
        'role', {'power', 'ground', 'i2c-scl', 'i2c-sda'}, ...
        'label', {'POWER', 'GROUND', 'I2C CLOCK', 'I2C DATA'})});
htmlPath = generateBreadboardDiagram('ESP32S3DevKitM', peripherals, ...
    'warnings', {'ESP32-S3 is 3.3V logic. Do NOT connect 5V to any GPIO pin.'}, ...
    'railPairs', 1);
```

---

## ESP32-WROOM (DevKit V1, DevKit C): Pin Constraints

These apply to the ESP32-WROOM boards only — **not to the ESP32-S3**.

| Constraint | Pins | Impact |
|-----------|------|--------|
| Flash pins (DO NOT USE) | D6–D11 (DevKit C breaks them out; V1 doesn't) | Wired to the module's flash. Using them crashes the board; if the user has a part on them, that's the diagnosis. |
| Input-only | D34, D35, D36 (VP), D39 (VN) | No output driver and no internal pull-up/pull-down. `writeDigitalPin` there does nothing; buttons and I2C there need external pull-ups. |
| Boot (strapping) pins | D0, D2, D5, D12, D15 (V1 has no D0) | Pull-ups/pull-downs here can stop the board booting. D2 is fine for an output such as an LED; D12 is the most sensitive. |
| ADC1 (analog OK with WiFi) | D32–D36, D39 | Safe for `readVoltage` even when WiFi is on. |
| ADC2 (analog only with WiFi off) | D2, D4, D12–D15, D25–D27 | `readVoltage` fails on these while WiFi is active. MATLAB has no analog input on D0. |
| Default I2C | D21 (SDA), D22 (SCL) | Usable as GPIO when I2C isn't needed. |

## ESP32-S3 (DevKit M): Pin Constraints

| Constraint | Pins | Impact |
|-----------|------|--------|
| Ordinary GPIO | D6–D11 | Normal pins on the S3 (D8/D9 are its I2C, D11 its SPI SDO). Its flash/PSRAM uses GPIO26–32; only D26 is on the header, and on modules with PSRAM (-N4R2) D26 is taken too. |
| Boot (strapping) pins | D0, D3, D45, D46 | Leave free; pull-ups/pull-downs here can stop the board booting. MATLAB can't use D0 or D1 at all. |
| Native USB | D19 (D−), D20 (D+) | Leave free; using them disables the USB port. |
| USB-serial console | D43 (TX), D44 (RX) | Carries the board's USB-UART link; don't wire parts to it. |
| Input-only | none | Every GPIO can drive an output. |
| ADC1 (analog OK with WiFi) | D2–D10 | Safe for `readVoltage` even when WiFi is on. |
| ADC2 (analog only with WiFi off) | D11–D20 | `readVoltage` fails on these while WiFi is active. |

## Debugging: Common Hardware Faults

| Symptom | Likely Cause | First Diagnostic Step |
|---------|-------------|----------------------|
| Board doesn't boot after wiring | A part pulling a boot pin (WROOM: D0, D2, D5, D12, D15; S3: D0, D3, D45, D46) | Disconnect the wires on boot pins, reset, reconnect one at a time |
| `readVoltage` errors or reads wrong | ADC2 pin with WiFi active, or a pin MATLAB has no analog input on | Move to an ADC1 pin (WROOM D32–D36/D39; S3 D2–D10) |
| I2C scan returns empty | Wrong pins for this board (WROOM D21/D22, S3 D8/D9), SDA/SCL swapped, no pull-ups | Check the wiring against the board sheet; read the line states with `readDigitalPin` |
| WROOM board crashes when a pin is used | A part on D6–D11 (flash pins, WROOM only) | Move the part to a free GPIO |
| Peripheral works intermittently | Loose jumper on the board's male pins, or too much load on 3V3 | Reseat the female-to-male jumpers; power heavy parts (servos, motors) from their own supply with a shared GND |

## Debugging: Diagnostic Hints

- **Built-in LED:** DevKit V1: D2 (`writeDigitalPin(a, 'D2', 1)`). DevKit C has
  no user LED, and the S3's RGB LED can't be driven with `writeDigitalPin`;
  on those, skip the built-in LED test and test the target pin with an LED.
- **3.3V only:** No pin is 5V tolerant. A part that outputs 5V signals needs a
  level shifter or voltage divider.
- **WiFi and analog:** if `readVoltage` misbehaves only with WiFi on, the pin
  is on ADC2.

----

Copyright 2026 The MathWorks, Inc.

----

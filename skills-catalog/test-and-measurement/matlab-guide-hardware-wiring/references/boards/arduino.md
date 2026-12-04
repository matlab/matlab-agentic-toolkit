# Arduino Family — Board-Specific Guidance

## Supported Boards

| Board | Voltage | Pin Map | Layout | Notes |
|-------|---------|---------|--------|-------|
| Nano 33 BLE | 3.3V | `nano33ble.json` | dip | BLE + IMU on-board |
| Nano 33 BLE Sense | 3.3V | `nano33blesense.json` | dip | BLE + sensors on-board. MATLAB reports it as `Nano33BLE` — connect with `arduino(port, 'Nano33BLE')` |
| Nano 33 IoT | 3.3V | `nano33iot.json` | dip | WiFi + BLE |
| Nano 3 | 5V | `nano3.json` | dip | Classic Nano (ATmega328P) |
| Nano ESP32 | 3.3V | `nanoesp32.json` | dip | ESP32-S3 in Nano form factor; USB 5V is on `VBUS` (no 5V pin) |
| Micro | 5V | `micro.json` | dip | ATmega32U4 |
| Pro Mini 328 (5V) | 5V | `promini328_5v.json` | dip | No USB; FTDI header end counts as the USB end |
| Pro Mini 328 (3.3V) | 3.3V | `promini328_3v.json` | dip | No USB; FTDI header end counts as the USB end |
| MKR1000 | 3.3V | `mkr1000.json` | module | WiFi |
| MKR1010 | 3.3V | `mkr1010.json` | module | WiFi + BLE |
| MKRZero | 3.3V | `mkrzero.json` | module | SD card slot |
| Uno | 5V | `uno.json` | shield | Classic reference board |
| Uno R4 WiFi | 5V | `unor4wifi.json` | shield | WiFi + BLE |
| Uno R4 Minima | 5V | `unor4minima.json` | shield | Uno R4 without wireless |
| Leonardo | 5V | `leonardo.json` | shield | ATmega32U4 |
| Mega 2560 | 5V | `mega2560.json` | shield | Extended pin count |
| Mega ADK | 5V | `megaadk.json` | shield | Mega 2560 layout + USB host |
| Due | 3.3V | `due.json` | shield | Mega-style layout but **3.3V** logic |
| Digital Sandbox | 3.3V | none | text only | SparkFun learning board (MATLAB treats it as a 3.3V Pro board). No pin map: give a text-only wiring table |

## Orientation

**`dip` boards** (Nano family, Micro, Pro Mini): the board straddles the center
channel with the **USB end on the left** (Pro Mini: FTDI header end). Their
headers are 0.6" apart, so they sit in rows d and h and cover the rows between;
wires go in the free holes outside the board. Count from the nearer end
("3rd from USB", "2nd from far end"); the board sheet's `Where:` line gives
every pin's position.

**`shield` boards** (Uno, Uno R4, Leonardo, Mega 2560/ADK, Due): header
**sockets**, so they don't plug into a breadboard. The board sits below the
breadboard with the USB end on the left, wired with male-to-male jumpers from
its sockets. Count along a named header: "on the digital header, 9th from
USB". Mega/Due's double header (D22–D53) is counted from the top.

**`module` boards** (MKR family): male header pins, but too wide to leave free
holes on both sides of one breadboard. They also sit below the breadboard,
wired with female-to-male jumpers onto the pins.

## Voltage Warnings

- **3.3V boards** (Nano 33 boards, Nano ESP32, MKR boards, Pro Mini 3.3V,
  Due): "Do NOT connect 5V signals to any GPIO pin — it will permanently
  damage the board."
- **5V boards** (Uno, Uno R4, Nano 3, Micro, Leonardo, Mega 2560/ADK, Pro Mini
  5V): safe with 5V peripherals. A 3.3V-only sensor (BMP280, BME280) gets a
  DANGER line: use a breakout with a level shifter, or a 3.3V board.
- **Pro Mini 5V** (`ProMini328_5V`): its `VCC` pin is 5V and the board has no
  3.3V output. Do not wire a 3.3V-only sensor to `VCC` — power it from an
  external 3.3V regulator, or use the 3.3V Pro Mini (`ProMini328_3V`).

## Pin Naming

Digital pins are `Dn`, analog pins `An`. Power pins differ by board (`3V3`,
`5V`, `VIN` on most; `VCC`/`RAW` on the Pro Mini; `VCC` (3.3V) and `5V` on the
MKR boards; `VBUS` on the Nano ESP32); use the ones the board sheet lists.
Protocol pins are aliases for digital or analog pins (e.g. `SDA` = `A4` on the
Nano 33 BLE).

| Board | I2C (SDA, SCL) | SPI | MATLAB serial |
|-------|----------------|-----|---------------|
| Uno, Uno R4, Nano 3, Nano 33, Nano ESP32, Pro Mini | A4, A5 | D11 SDO, D12 SDI, D13 SCK | Nano 33: `SerialPort` 1 on TX/RX; others: none |
| Leonardo | D2, D3 | 6-pin ICSP header only (SDI pin 1, SCK pin 3, SDO pin 4); CS on any digital pin | `SerialPort` 1 on D1/D0 |
| Micro | D2, D3 | MOSI/MISO/SCK header pins; CS on any digital pin | `SerialPort` 1 on D1/D0 |
| Mega 2560/ADK | D20, D21 | D51 SDO, D50 SDI, D52 SCK | ports 1–3: D18/D19, D16/D17, D14/D15 |
| Due | D20, D21; second bus SDA1/SCL1 | 6-pin SPI header only (SDI pin 1, SCK pin 3, SDO pin 4); CS on any digital pin | ports 1–3: D18/D19, D16/D17, D14/D15 |
| MKR boards | D11, D12 | D8 SDO, D10 SDI, D9 SCK | `SerialPort` 1 on D14/D13 |

The ICSP/SPI header has **male** pins: wire it with female-to-male jumpers.

## Example: Single Servo

On a Nano 3 the 5V pin is powered from USB. On the Nano 33 boards it is dead
unless the VUSB jumper is closed (see Common Gotchas), so power their servos
from an external 5V supply with a shared GND.

```matlab
peripherals = struct( ...
    'name', {'SG90 Servo'}, ...
    'connections', {struct( ...
        'peripheralPin', {'SIG', 'VCC', 'GND'}, ...
        'boardPin', {'D9', '5V', 'GND'}, ...
        'role', {'pwm', 'power', 'ground'}, ...
        'label', {'SIGNAL', 'POWER', 'GROUND'})});
htmlPath = generateBreadboardDiagram('Nano3', peripherals, ...
    'warnings', {'USB 5V suits one small servo (SG90). Use an external 5V supply with a shared GND for larger or multiple servos.'}, ...
    'railPairs', 1);
```

## Example: I2C Display on an Uno (board beside the breadboard)

```matlab
peripherals = struct( ...
    'name', {'16x2 LCD (I2C)'}, ...
    'connections', {struct( ...
        'peripheralPin', {'VCC', 'GND', 'SCL', 'SDA'}, ...
        'boardPin', {'5V', 'GND', 'A5', 'A4'}, ...
        'role', {'power', 'ground', 'i2c-scl', 'i2c-sda'}, ...
        'label', {'POWER', 'GROUND', 'I2C CLOCK', 'I2C DATA'})});
htmlPath = generateBreadboardDiagram('Uno', peripherals, 'railPairs', 1);
```

## Common Gotchas

| Issue | Detail |
|-------|--------|
| Servo power on 3.3V board | Standard servos expect 5V. Use an external 5V supply for the servo VCC, share GND with the board. |
| 5V pin dead on Nano 33 boards | On the Nano 33 BLE, BLE Sense and IoT, the **5V pin carries no power unless the VUSB solder jumper on the underside is closed** (Arduino pinout note). A servo or relay wired to "5V" on an unmodified board gets nothing. |
| Nano 33 BLE Sense board name | MATLAB has no separate `Nano33BLESense` board. Connect with `arduino(port, 'Nano33BLE')`; use `Nano33BLESense` only for `generateBreadboardDiagram`. |
| SPI pin conflicts | D13 is both SPI SCK and the built-in LED on the Uno, Nano and Pro Mini boards. If using SPI, expect the LED to flicker. |
| A4/A5 dual use | On the Uno, Uno R4, Nano and Pro Mini boards A4/A5 are also the I2C bus: you can't use I2C and analog input on A4/A5 at the same time. |
| A6/A7 on Nano 3 and Pro Mini | Analog input only — no digital use. |
| D0/D1 | Uno, Nano 3, Pro Mini: they carry the USB-serial link. Uno R4, Nano ESP32: MATLAB can't use them. None of these has a MATLAB serial device (no `fixedPins.UART`). On Leonardo, Micro and the Nano 33 boards D0/D1 (TX/RX) are MATLAB's `SerialPort` 1. On Mega/Due the serial ports are D18/D19, D16/D17 and D14/D15, never D0/D1. |
| Pushing an Uno/Mega into the breadboard | Uno-style boards have female sockets — they sit beside the breadboard. Use male-to-male jumpers from each socket. |

---

## Debugging: Pin Constraints

| Board | Analog pins for `readVoltage` | Built-in LED | Notes |
|-------|-------------------------------|--------------|-------|
| Uno, Uno R4 WiFi, Uno R4 Minima | A0–A5 | D13 | A4/A5 do analog OR I2C, not both |
| Nano 3 | A0–A7 | D13 | A6/A7 analog only |
| Nano 33 BLE, BLE Sense, IoT | A0–A3, A6, A7 | D13 | `readVoltage` on A4/A5 errors (I2C-dedicated) |
| Nano ESP32 | A0–A7 | D13 | 3.3V; RGB LED is separate |
| Pro Mini (5V, 3.3V) | A0–A7 | D13 | A6/A7 analog only |
| Leonardo, Micro | A0–A5, plus A6–A11 (on D4, D6, D8, D9, D10, D12) | D13 | I2C on D2/D3 |
| Mega 2560, Mega ADK | A0–A15 | D13 | I2C on D20/D21, separate from analog pins |
| Due | A0–A11 | D13 | 3.3V analog range |
| MKR1000, MKR1010 | A0–A6 | **D6** | Not D13 (D13 is serial RX on MKR boards) |
| MKRZero | A0–A6 | **D32** (on-board only) | Not D13 |

**Key rule:** On Nano 33 boards, **never use `readVoltage` on A4 or A5** — they
are I2C-dedicated and will produce an error. Use `readDigitalPin` to check
I2C line states instead.

## Debugging: Common Hardware Faults

| Symptom | Likely Cause | First Diagnostic Step |
|---------|-------------|----------------------|
| LED doesn't light when writing HIGH | Dead LED, wrong polarity, no current-limiting resistor, wrong pin | Test LED directly between 3.3V (or 5V) and GND through a resistor — rules out dead LED in one step |
| I2C scan returns empty | Faulty sensor, wrong bus number, SDA/SCL swapped, no pull-ups | Read SDA/SCL digital states — both should be HIGH at idle. If LOW, a device is pulling the bus down |
| Sensor returns constant value | Loose connection, wrong power voltage, sensor needs init sequence | Check power pin voltage; reseat connections; verify sensor datasheet for init requirements |
| Servo doesn't move | Insufficient power (servo on 3.3V pin), wrong signal pin, stale servo object | Test pin with an LED first; check if servo needs 5V external power |
| Relay doesn't trigger | 3.3V board driving 5V relay, insufficient GPIO current | Check relay module specs — most need 5V logic and more current than a GPIO can source directly |
| Multiple I2C devices, some not found | Address conflict, one faulty device pulling bus low | Disconnect all except one, scan, then swap — isolate which device causes the failure |

## Debugging: Diagnostic Hints

- **Built-in LED pin:** use the table above (D13 on most boards, D6 on the
  MKR1000/1010). `writeDigitalPin(a, '<LED pin>', 1)` is the first sanity
  check. If it returns without error but the LED stays dark, check the LED pin
  for this board: a write that succeeds means MATLAB is talking to the board.
- **I2C bus numbers:** Nano 33 BLE has bus 0 (external, A4/A5) and bus 1
  (internal sensors). External sensors are always on bus 0:
  `scanI2CBus(a, 0)`.
- **3.3V logic warning:** On 3.3V boards, GPIO output is 3.3V. Some 5V
  peripherals (relays, some sensor modules) need a level shifter or 5V-tolerant
  input. If a peripheral works on an Uno (5V) but not on a Nano 33 BLE (3.3V),
  voltage mismatch is the likely cause.
- **Pull-up resistors:** if adding external I2C pull-ups, use 4.7kΩ to the
  board's logic voltage — never pull up to 5V on a 3.3V board.
- **5V pin on Nano 33 boards:** if a 5V peripheral (servo, relay, 5V sensor) is
  powered from the 5V pin and does nothing, ask first whether the VUSB jumper on
  the underside is soldered. Without it the 5V pin is dead; use an external 5V
  supply (shared GND) or close the jumper.
- **PWM pins:** `writePWMVoltage`/`writePWMDutyCycle` work only on the board
  sheet's `PWM:` pins (e.g. Uno D3, D5, D6, D9–D11; MKR boards have no PWM on
  D9). A pin already used by a `servo` object is reserved — see "Pins already
  in use" in the debugging guide.

----

Copyright 2026 The MathWorks, Inc.

----

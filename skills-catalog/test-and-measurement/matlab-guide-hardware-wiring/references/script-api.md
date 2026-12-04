# Script & Function API Reference

## Key Functions

| Function | Purpose | Capability | Toolbox |
|----------|---------|------------|---------|
| `generateBreadboardDiagram` | Breadboard layout diagram (programmatic) | Wiring | (skill script) |
| `uifigure` | Create figure for `uihtml` display | Wiring | (core MATLAB) |
| `uihtml` | Display HTML content inside MATLAB | Wiring | (core MATLAB) |
| `writeDigitalPin` | Write HIGH/LOW to test a pin | Debugging | Arduino Support Package |
| `readDigitalPin` | Read pin state (HIGH/LOW) for diagnostics | Debugging | Arduino Support Package |
| `readVoltage` | Measure voltage on valid analog pins | Debugging | Arduino Support Package |
| `scanI2CBus` | Scan I2C bus for connected devices | Debugging | Arduino Support Package |
| `configurePin` | Check or change pin mode | Debugging | Arduino Support Package |

## Script: getBoardWiringInfo

**Location:** `scripts/getBoardWiringInfo.m`

`getBoardWiringInfo(boardName)` prints a compact wiring sheet in one call:
layout and counting landmark, logic voltage, power pins with their source
(registry `powerSource`), I2C/SPI/serial pins and `SerialPort`, free GPIO
(excluding protocol, `avoidPins` and `inputOnlyPins`), `PWM:` pins
(`pwmPins`), board `notes`, a `Where:` line with each listed pin's position
grouped by header ("digital header: D9 9th from USB, ..."), the
`generateBreadboardDiagram` call, and the board guide path.
`getBoardWiringInfo(boardName, partNames)` adds each part's entry from
`assets/peripherals.json`, or says it isn't catalogued. Hyphenated connect names
(`ESP32-WROOM-DevKitV1`) resolve to registry keys. Boards without a pin map
print a note to give a text-only table. Returns the same facts as a struct.

## Script: pinLocationText

**Location:** `scripts/pinLocationText.m`

`[locs, sides, rows] = pinLocationText(pinMap, boardInfo)` takes `pinMap`, the
decoded `assets/pin-maps/<family>/<board>.json`, and `boardInfo`, that board's
`assets/board-registry.json` entry. It gives every pin's
position in words (`count`, `finder`, `group`, `short`), the header sides in
row order, and the breadboard rows a dip board's headers sit in (from
`pinRowSpan`). Both scripts use it, so the board sheet's `Where:` line and the
diagram's "Find D9: ..." text always agree.

## Script: generateBreadboardDiagram

**Location:** `scripts/generateBreadboardDiagram.m`

Generates a complete breadboard layout programmatically. The board is drawn from
its pin map (`side`/`row` per pin) — no support-package board images are read or
embedded. Peripherals go in the top half, power rails at the bottom, followed by
numbered step-by-step wiring instructions.

The board's `formFactor` in `assets/board-registry.json` selects the layout:

| `formFactor` | Layout | Wire source in steps |
|--------------|--------|----------------------|
| `dip` | Board straddles the center channel; its headers sit in the rows set by `pinRowSpan` | A free hole beside the pin, outside the board, e.g. `hole c5` |
| `shield` | Board drawn below the breadboard; `right` header on its top edge, `left` header on its bottom edge, extra sides as vertical columns at the far end | `the D9 socket on the board` → hole, marked `(male-to-male jumper)` |
| `module` | Same layout as `shield`, for boards with male header pins that are too wide for free holes on both sides of a breadboard (ESP32 DevKits, MKR) | `the D21 pin on the board` → hole, marked `(female-to-male jumper)` |

Pins on sides other than `left`/`right` (e.g. the Pro Mini's `bottom` pads) are drawn
as off-header pins and wired with flying jumpers. Counting text and the
orientation "Step 0" come from the registry `landmarks` (`rowStart` = end
nearest row 1, `rowEnd` = opposite end) and, for shields, `headers` names.

**Inputs:**
- `boardName` (string) — board name matching a pin map file
- `peripherals` (struct array) — `.name` + `.connections` (`.peripheralPin`,
  `.boardPin`, `.role`, `.label`), with `boardPin = '~'` (bridge) and
  `role = 'bridge'` for components that share a breadboard column. Optional
  `.voltage` (e.g. `'3.3V'`, `'5V'`, `'3.3-5V'`) for parts not in
  `assets/peripherals.json`; it overrides the catalog's supply range
- Name-value: `'warnings'`, `'title'`, `'display'` (default true),
  `'outputDir'` (default: MATLAB's current folder, or `tempdir` if it's
  read-only), `'railPairs'` (1 or 2, default 1; a second supply switches to 2)

Roles are case-insensitive (`'Power'`, `'GND'`, `'i2c_sda'` work). An unknown
role, two pins with the same name on one part, or a `'~'` pin that isn't
chained to a neighbor is an error (`openBridge`). Each wire end gets its own breadboard hole:
a board pin shared by several parts uses another free hole beside the pin while
there is one; otherwise (and always on shield sockets) a short jumper carries
the signal on from the first part to the next. Three or more different supplies is an error
(`tooManySupplies`), because a breadboard has two + rails.

**Example: I2C sensor plus a resistor and LED.** Take the pins from
`getBoardWiringInfo`. The resistor and LED are chained with `'~'` (last pin of
one, first pin of the next):

```matlab
peripherals = struct( ...
    'name', {'<SensorName>', '220 Ohm Resistor', 'LED'}, ...
    'connections', { ...
        struct('peripheralPin', {'VCC','GND','SCL','SDA'}, ...
            'boardPin', {'<PowerPin>','GND','<SCLPin>','<SDAPin>'}, ...
            'role', {'power','ground','i2c-scl','i2c-sda'}, ...
            'label', {'POWER','GROUND','I2C CLOCK','I2C DATA'}), ...
        struct('peripheralPin', {'Leg 1','Leg 2'}, ...
            'boardPin', {'<GPIOPin>','~'}, ...
            'role', {'signal','bridge'}, ...
            'label', {'FROM <GPIOPin>','TO LED'}), ...
        struct('peripheralPin', {'Anode (+)','Cathode (-)'}, ...
            'boardPin', {'~','GND'}, ...
            'role', {'bridge','ground'}, ...
            'label', {'FROM RESISTOR','GROUND'})});
generateBreadboardDiagram('<BoardName>', peripherals, 'railPairs', 1, ...
    'warnings', {'<voltage or power note, if any>'});
```

**Example: voltage divider on a 5V output.** `'~'` joins only two parts, so
the node where three parts meet (the 1k, the 2k and the board pin) uses the
board pin on each part. The output pin goes last on the sensor so it can chain
into the 1k. The script then reports the divided voltage (here about 3.3V)
instead of a 5V DANGER:

```matlab
peripherals = struct( ...
    'name', {'HC-SR04 Ultrasonic Sensor', '1k Resistor', '2k Resistor'}, ...
    'connections', { ...
        struct('peripheralPin', {'VCC','GND','TRIG','ECHO'}, ...
            'boardPin', {'VIN','GND','D5','~'}, ...
            'role', {'power','ground','signal','bridge'}, ...
            'label', {'POWER','GROUND','TRIGGER','TO DIVIDER'}), ...
        struct('peripheralPin', {'Leg 1','Leg 2'}, ...
            'boardPin', {'~','D18'}, ...
            'role', {'bridge','signal'}, ...
            'label', {'FROM ECHO','TO D18'}), ...
        struct('peripheralPin', {'Leg 1','Leg 2'}, ...
            'boardPin', {'D18','GND'}, ...
            'role', {'signal','ground'}, ...
            'label', {'FROM D18','GROUND'})});
generateBreadboardDiagram('ESP32WROOMDevKitV1', peripherals, 'railPairs', 1);
```

**Printed:** Step 0 (orientation), one plain-text line per wiring step (with
its counting hint and power-source note), one `DANGER:`/`INFO:` line per safety
check, `Wiring diagram saved to: <full path>`, and `Opened in a MATLAB window:
"<title>".` when `display` is true. Relay this instead of reading the HTML.

**Output:** `htmlPath` (string). The HTML `<head>` embeds the inputs as JSON in
`<script type="application/json" id="wiring-spec">` so tools can read the wiring
without parsing the SVG: `board`, `formFactor`, `steps` (number of wiring steps),
`warnings`, `checks` (safety-check results, each with `severity` `danger` or
`info` and `text`), and per connection `peripheral`, `peripheralPin`, `boardPin`,
`role`, `label`, `finder` (the counting text, e.g. `4th from USB, row h`) and
`rail` (`bottom +`, `top +` or `bottom -` for power and ground), plus
`railPairs` and `supplies` (the distinct power pins).

**Safety checks** run before drawing. Each peripheral is matched by name
against `assets/peripherals.json` (first match wins), and its `voltage` field
overrides the catalog. Checks: power or ground wired to the opposite pin type
(short); supply voltage above (danger) or below (info) the part's range; a
part that needs a driver wired to a GPIO pin; 5V signals into a 3.3V board;
a 3.3V part on a 5V board; an LED with no series resistor; a resistor with no
value (info); a part that's neither catalogued nor given a `voltage` (info).
Danger results are listed first in red on the diagram and also raised as
`generateBreadboardDiagram:unsafeWiring` warnings.

**Power steps** add where the pin's power comes from, using the registry's
`powerSource` (e.g. "5V is powered by the USB cable", or the VUSB-jumper note
on Nano 33 boards).

**Key features** (handled automatically by the script): labeled breadboard grid,
board drawn per form factor, counting badges, power rails with automatic
routing, physical component rendering (resistor color bands, LED glow/polarity,
sensor module boxes), wire endpoint dots at both ends, bridge-pin column sharing.
The SVG scales to the window width, and the MATLAB figure is sized from the
screen.

----

Copyright 2026 The MathWorks, Inc.

----

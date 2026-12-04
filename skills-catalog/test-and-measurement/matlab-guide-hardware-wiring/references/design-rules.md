# Design Rules for Beginner-Friendly Wiring Diagrams

## Design Rules

All diagrams are breadboard layouts drawn by `generateBreadboardDiagram`. The
board is rendered from its pin map — support-package board artwork is never read,
traced, or embedded in generated HTML.

| # | Rule | Rationale |
|---|------|-----------|
| 1 | Unconnected pin labels in muted gray; connected pin labels in the wire color | Reduces overwhelm — beginners only need the pins they use |
| 2 | Draw the board to match how it is physically used (`dip` straddles the center channel; `shield` and `module` sit beside the breadboard) | A beginner copies the picture — never show an Uno/Mega pushed into breadboard holes |
| 3 | Use counting instructions ("6th from USB") | Beginners can count physical pins; they can't always read silkscreen text |
| 4 | Step-number each wire (1, 2, 3...) | Gives a clear order to follow |
| 5 | Color-match labels on board AND peripheral | Same color = same wire = these two connect |
| 6 | Include "Step 0: Orient your board", generated from the registry `landmarks` | Beginners don't know which end is which; orientation varies by board |
| 7 | Dark background theme | Colors pop against dark backgrounds |
| 8 | Label pins with their printed name (D20, not the alias SDA) on the board; aliases go in the step text | The board silkscreen shows the printed name |
| 9 | Peripherals in the top half, power rails at the bottom | Consistent layout; rails are shared by every component |
| 10 | Warning box (red border) at bottom | Prevents damage to board or components |
| 11 | Semi-transparent endpoint dots at BOTH wire ends | A wire with no visible anchor is ambiguous — dots at source and destination confirm where each connection starts and ends |
| 12 | No resistor pin labels (Leg 1 / Leg 2) | Beginners recognize resistors by color bands, not leg numbers; labels add clutter. LEDs keep polarity labels (long/short leg) because polarity matters. |
| 13 | Endpoint dot style: `fill-opacity="0.3"`, colored stroke, `r="6"` | Semi-transparent fill lets the breadboard hole show through; colored stroke matches the wire color for visual continuity |

## Board Rendering

| `formFactor` | Board drawing | Wire source |
|--------------|---------------|-------------|
| `dip` | Dark module across the center channel; its `left` and `right` headers sit in the rows set by the registry `pinRowSpan` (e.g. rows d and h for a 0.6" Nano), row 1 at the left. Antenna/USB blocks drawn at the ends named in `landmarks`. Other sides (e.g. the Pro Mini's `bottom` pads) are off-header pins inside the module, wired with flying jumpers. | A free hole in the same column, outside the board; one wire per hole |
| `shield` | Dark board below the breadboard; `right` header on the top edge, `left` header on the bottom edge (offset half a column so wires pass between pins), extra sides as vertical socket columns at the far end. | The header socket itself (male-to-male jumper) |
| `module` | Same as `shield`, for boards with male header pins too wide to leave free holes on both sides of a breadboard (ESP32 DevKits, MKR). | The header pin itself (female-to-male jumper) |

## Overlap Avoidance

- Labels on opaque backgrounds — prevents text from mixing with wires
- Counting badges use tiers per header side so adjacent badges never overlap
- Shield jumpers each get their own horizontal lane between the board and the breadboard
- Shared board pins (e.g., 3V3 used by two peripherals) wire to the rail once; each peripheral gets its own rail-to-peripheral wire
- Step circles placed on wire segments, not on labels or pins
- Wires are drawn before peripheral boxes so component labels stay readable

## Wire Color Palette

| Role | Hex | CSS Name |
|------|-----|----------|
| Signal / Data | #FF8C0D | orange |
| Power (Vcc) | #E1260C | red |
| Ground | #7A7A7A | gray |
| I2C SDA | #3380D9 | blue |
| I2C SCL | #8C40BF | purple |
| SPI CLK | #D4A017 | yellow |
| SPI SDO | #3380D9 | blue |
| SPI SDI | #D9338C | pink |
| SPI CS | #8C40BF | purple |
| SPI DC | #17A2B8 | teal |
| SPI RST | #B5651D | brown |
| PWM / Extra | #1AA673 | green |

## Pin Map Schema

Each board pin map is a JSON file at `assets/pin-maps/<family>/<board>.json`. It
records pin positions as header side + row only — no drawing coordinates:

```json
{
  "board": "Nano33BLE",
  "family": "arduino",
  "totalPinsPerSide": 15,
  "voltage": "3.3V",
  "fixedPins": {
    "SPI":  {"SDO": "D11", "SDI": "D12", "SCK": "D13", "CS": "D10"},
    "I2C":  {"SDA": "A4", "SCL": "A5"},
    "UART": {"TX": "TX", "RX": "RX"}
  },
  "pins": {
    "D13": {"side": "left", "row": 1},
    "D12": {"side": "right", "row": 1},
    "3V3": {"side": "left", "row": 2},
    "D11": {"side": "right", "row": 2}
  },
  "pinAliases": {
    "GND": "GND_R",
    "SDA": "A4",
    "SCL": "A5"
  }
}
```

### Required Fields

| Field | Type | Description |
|-------|------|-------------|
| `board` | string | Board display name |
| `family` | string | Board family (must match parent directory name) |
| `voltage` | string | Board logic-level voltage (`"3.3V"` or `"5V"`) |
| `fixedPins` | object | Protocol-to-pin mappings (SPI, I2C, UART, etc.) |
| `pins` | object | Pin name to `side` (`left`, `right`, or an extra side such as `bottom`, `bottom-inner`, `icsp`) and 1-based `row` along that side, row 1 at the `landmarks.rowStart` end |

### Optional Fields

| Field | Type | Description |
|-------|------|-------------|
| `totalPinsPerSide` | number or object | Header positions per side, including unmapped positions (drawn as unlabeled sockets). Defaults to the highest `row`. Object form: `{"left": 13, "right": 18}` |
| `pinAliases` | object | Alternative pin names mapped to canonical names (e.g., `"GND"` -> `"GND_R"`; MATLAB names such as Due `"D70"` -> `"SDA1"`) |
| `pwmPins` | string array | Pins MATLAB can drive with `writePWMVoltage`/`writePWMDutyCycle` (support package `PinsPWM`), in pin-map names |
| `servoPins` | string array | Pins MATLAB can drive a `servo` on (`PinsServo`); a `pwm` role on any other pin gets an INFO note |

Duplicate pins use suffixes `_L`, `_R`, `_B`, `_T`, `_M` plus an optional digit
(`GND_L1`, `RST_R`); the suffix is stripped in diagram labels.

### fixedPins

Maps protocol names to their fixed pin assignments on this board. The agent reads
these at runtime to determine pin assignments — never hardcode protocol pins.

Each protocol key (e.g., `"SPI"`, `"I2C"`, `"UART"`) maps signal names to board
pin names:

```json
"fixedPins": {
  "SPI":  {"SDO": "D11", "SDI": "D12", "SCK": "D13", "CS": "D10"},
  "I2C":  {"SDA": "A4", "SCL": "A5"}
}
```

A board's first I2C bus is `"I2C"`; a second bus is `"I2C1"` (Due SDA1/SCL1,
Pico GP26/GP27), in the order the support package's `PinsI2C` lists them.
Boards whose SPI is only on the 6-pin ICSP/SPI header (Due, Leonardo) put
those pins on an `icsp` side at their ICSP pin numbers (SDI 1, SCK 3, SDO 4)
and use any digital pin for `CS`.

`"UART"` holds the pins MATLAB's serial device uses, plus `port` — the
`SerialPort` value for `device(a, 'SerialPort', port, ...)`:
`"UART": {"TX": "D18", "RX": "D19", "port": 1}`. Extra serial ports use
`"UART2"`, `"UART3"`. Take the pins from `PinsSerial` in the support package's
`boards.xml`, never from the board's TX/RX silkscreen — that is usually the
USB link MATLAB itself uses. Omit `"UART"` on boards where MATLAB has no
serial device (not in `arduinoio.internal.ArduinoConstants.SerialLibrarySupportBoards`).

## Board Registry Schema

`assets/board-registry.json` maps board names to their family, form factor, and
orientation landmarks:

```json
{
  "Nano33BLE": {
    "family": "arduino",
    "formFactor": "dip",
    "landmarks": {"rowStart": "USB", "rowEnd": "far"}
  },
  "Uno": {
    "family": "arduino",
    "formFactor": "shield",
    "powerSource": {"5V": "usb", "VIN": "external"},
    "landmarks": {"rowStart": "USB", "rowEnd": "far"},
    "headers": {"left": "power/analog header", "right": "digital header"}
  }
}
```

| Field | Type | Description |
|-------|------|-------------|
| `family` | string | Board family — determines the `pin-maps/` subdirectory and `boards/<family>.md` guide |
| `formFactor` | string | `dip` (plugs into the breadboard), `shield` (header sockets; sits beside the breadboard) or `module` (male pins, too wide for one breadboard; sits beside it) |
| `pinRowSpan` | number | `dip` boards: distance between the two long headers in 0.1" steps (Nano 6, Pico 7). Decides which breadboard rows the headers sit in and which holes stay free for wires |
| `landmarks.rowStart` | string | Physical feature at the row-1 end (`USB`, `antenna`, `FTDI header`) — used in counting text ("3rd from USB") and Step 0 |
| `landmarks.rowEnd` | string | Feature at the opposite end; `far` renders as "far end" |
| `headers` | object | Optional. Display names per pin-map side, used in step text ("on the digital header, 6th from USB"). Required for `shield` boards and for any extra sides |
| `notes` | string array | Short board gotchas printed by `getBoardWiringInfo` (e.g. "5V pin is dead unless the VUSB solder jumper is closed") |
| `avoidPins` | string array | Optional. Header pins left out of the suggested GPIO (boot pins, MATLAB's USB link) |
| `inputOnlyPins` | string array | Optional. Pins that can't drive outputs; listed separately |
| `powerSource` | object | Optional. Where each power pin gets its supply: `usb` (live from the USB cable), `usb-jumper` (only with the VUSB solder jumper closed), `external` (needs its own supply, e.g. VIN), `adapter` (Pro Mini VCC from the FTDI adapter). Shown on each power step, and used for the supply-voltage checks. Leave a pin out when unsure |

----

Copyright 2026 The MathWorks, Inc.

----

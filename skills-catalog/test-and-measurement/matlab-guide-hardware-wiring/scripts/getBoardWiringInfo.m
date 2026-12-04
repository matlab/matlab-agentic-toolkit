function info = getBoardWiringInfo(boardName, partNames)
%getBoardWiringInfo Print a compact wiring sheet for a board in one call.
%   info = getBoardWiringInfo(boardName) prints the facts needed to plan a
%   breadboard wiring: logic voltage, layout, power pins and where their
%   power comes from, protocol pins, free GPIO pins, and board gotchas.
%
%   info = getBoardWiringInfo(boardName, partNames) also looks each part up
%   in assets/peripherals.json (supply range, signal level, driver needs).
%
%   boardName is the diagram name (e.g. "Nano33BLE", "ESP32WROOMDevKitV1");
%   the connect names with hyphens ("ESP32-WROOM-DevKitV1") also work.
%
%   The Where line gives each listed pin's position ("D9 9th from USB"),
%   from pinLocationText, the same text generateBreadboardDiagram prints.

% Copyright 2026 The MathWorks, Inc.

arguments
    boardName (1,1) string
    partNames (1,:) string = string.empty
end

skillDir = fileparts(fileparts(mfilename('fullpath')));
assetsDir = fullfile(skillDir, 'assets');
registry = jsondecode(fileread(fullfile(assetsDir, 'board-registry.json')));

key = matchBoardKey(boardName, string(fieldnames(registry)));
info = struct('board', boardName, 'hasPinMap', ~isempty(key));
if isempty(key)
    fprintf(['%s has no pin map, so no diagram can be drawn. Give a text-only ' ...
        'wiring table with this header:\n' ...
        '| # | Peripheral Pin | Board Pin | Role | Wire Color |\n'], boardName);
    if nargout == 0
        clear info;
    end
    return;
end

boardInfo = registry.(key);
pinMap = jsondecode(fileread(fullfile(assetsDir, 'pin-maps', boardInfo.family, ...
    lower(key) + ".json")));
parts = jsondecode(fileread(fullfile(assetsDir, 'peripherals.json'))).parts;

pins = displayNames(fieldnames(pinMap.pins));
isGpio = ~cellfun(@isempty, regexp(pins, '^(D|A|GP)\d+$', 'once'));
protocolPins = fixedPinNames(pinMap);
avoid = optionalList(boardInfo, 'avoidPins');
inputOnly = optionalList(boardInfo, 'inputOnlyPins');
freeGpio = pins(isGpio & ~ismember(pins, [protocolPins, avoid, inputOnly]));

info.board = string(key);
info.family = boardInfo.family;
info.formFactor = boardInfo.formFactor;
info.voltage = pinMap.voltage;
info.powerPins = powerSummary(pins, pinMap.voltage, boardInfo);
info.buses = busSummary(pinMap.fixedPins);
info.freeGpio = sortPins(freeGpio);
info.inputOnly = inputOnly;
info.avoid = avoid;
info.notes = optionalList(boardInfo, 'notes');
info.parts = partSummary(partNames, parts);
info.pwmPins = {};
if isfield(pinMap, 'pwmPins')
    info.pwmPins = cellstr(pinMap.pwmPins)';
end
info.where = whereSummary(pinMap, boardInfo, ...
    [powerFields(pinMap), protocolPins, info.freeGpio, inputOnly]);
info.guide = "references/boards/" + boardInfo.family + ".md";

if strcmp(info.formFactor, 'shield')
    layout = 'shield: sits beside the breadboard, wire it with male-to-male jumpers';
elseif strcmp(info.formFactor, 'module')
    layout = ['module: too wide for free holes on both sides of a breadboard, so it ' ...
        'sits beside it; wire it with female-to-male jumpers'];
else
    layout = 'dip: straddles the breadboard''s center channel';
end
fprintf('Board: %s (%s, %s; count pins from the %s end)\n', key, info.family, ...
    layout, boardInfo.landmarks.rowStart);
fprintf('Logic: %s\n', info.voltage);
fprintf('Power: %s\n', strjoin(info.powerPins, ' | '));
fprintf('Buses: %s\n', strjoin(info.buses, ' | '));
fprintf('Free GPIO: %s\n', compactPins(info.freeGpio));
if ~isempty(info.pwmPins)
    fprintf('PWM (writePWMVoltage/writePWMDutyCycle): %s\n', compactPins(sortPins(info.pwmPins)));
end
if ~isempty(inputOnly)
    fprintf('Input-only: %s\n', strjoin(inputOnly, ', '));
end
if ~isempty(avoid)
    fprintf('Avoid: %s\n', strjoin(avoid, ', '));
end
for k = 1:numel(info.notes)
    fprintf('Note: %s\n', info.notes{k});
end
fprintf('Where: %s\n', info.where);
for k = 1:numel(info.parts)
    fprintf('Part: %s\n', info.parts{k});
end
fprintf('Draw: generateBreadboardDiagram(''%s'', peripherals, ''railPairs'', 1)\n', key);
fprintf('Guide (debugging, edge cases): %s\n', info.guide);

if nargout == 0
    clear info;
end
end

function key = matchBoardKey(boardName, keys)
    % Case- and hyphen-insensitive match against the registry keys.
    norm = @(s) lower(regexprep(s, '[-_ ]', ''));
    key = keys(norm(keys) == norm(boardName));
    if isempty(key)
        key = '';
    else
        key = char(key(1));
    end
end

function names = displayNames(fields)
    % Pin-map field names -> board names ("x3V3" -> "3V3", "GND_L1" -> "GND").
    names = regexprep(fields', '^x(?=\d)', '');
end

function list = optionalList(s, field)
    list = {};
    if isfield(s, field)
        list = cellstr(s.(field))';
    end
end

function names = fixedPinNames(pinMap)
    names = {};
    buses = fieldnames(pinMap.fixedPins);
    for b = 1:numel(buses)
        sig = pinMap.fixedPins.(buses{b});
        for f = fieldnames(sig)'
            if ~strcmp(f{1}, 'port')
                names{end+1} = resolveAlias(char(sig.(f{1})), pinMap); %#ok<AGROW>
            end
        end
    end
end

function pin = resolveAlias(pin, pinMap)
    if isfield(pinMap, 'pinAliases')
        fn = matlab.lang.makeValidName(pin);
        if isfield(pinMap.pinAliases, fn)
            pin = pinMap.pinAliases.(fn);
        end
    end
end

function lines = busSummary(fixedPins)
    lines = {};
    for b = fieldnames(fixedPins)'
        sig = fixedPins.(b{1});
        parts = {};
        port = '';
        for f = fieldnames(sig)'
            if strcmp(f{1}, 'port')
                port = sprintf(', SerialPort %d', sig.port);
            else
                if strcmp(f{1}, sig.(f{1}))
                    parts{end+1} = f{1}; %#ok<AGROW> pin named after its signal (see Where)
                else
                    parts{end+1} = sprintf('%s %s', f{1}, sig.(f{1})); %#ok<AGROW>
                end
            end
        end
        label = b{1};
        if startsWith(label, 'UART')
            label = ['Serial' label(5:end)];
        end
        lines{end+1} = sprintf('%s: %s%s', label, strjoin(parts, ', '), port); %#ok<AGROW>
    end
    if ~isfield(fixedPins, 'UART')
        lines{end+1} = 'Serial: none (MATLAB has no serial device on this board)';
    end
end

function lines = powerSummary(pins, voltage, boardInfo)
    power = unique(regexprep(pins(~cellfun(@isempty, regexp(pins, ...
        '^(3V3(?!_EN)|5V|VUSB|VBUS|VSYS|VIN|RAW|VCC)', 'once'))), '_[LRBTM]\d*$', ''), 'stable');
    sources = struct();
    if isfield(boardInfo, 'powerSource')
        sources = boardInfo.powerSource;
    end
    lines = {};
    for k = 1:numel(power)
        pin = power{k};
        fn = matlab.lang.makeValidName(pin);
        kind = '';
        if isfield(sources, fn)
            kind = sources.(fn);
        end
        switch kind
            case 'usb'
                desc = 'from USB';
            case 'usb-jumper'
                desc = 'from USB only with the VUSB jumper closed';
            case 'external'
                desc = 'needs an external supply';
            case 'adapter'
                desc = 'from the FTDI adapter';
            otherwise
                desc = '';
        end
        level = pinLevel(pin, voltage);
        lines{end+1} = strtrim(sprintf('%s%s %s', pin, level, ternaryText(desc))); %#ok<AGROW>
    end
    if any(startsWith(pins, 'GND'))
        lines{end+1} = 'GND';
    end
end

function level = pinLevel(pin, voltage)
    if startsWith(pin, '3V3')
        level = ' 3.3V';
    elseif startsWith(pin, '5V') || any(strcmp(pin, {'VUSB', 'VBUS'}))
        level = ' 5V';
    elseif strcmp(pin, 'VCC')
        level = [' ' voltage];
    else
        level = '';
    end
end

function s = ternaryText(desc)
    s = '';
    if ~isempty(desc)
        s = ['(' desc ')'];
    end
end

function lines = partSummary(partNames, parts)
    lines = {};
    for n = 1:numel(partNames)
        name = char(partNames(n));
        hit = [];
        for k = 1:numel(parts)
            if ~isempty(regexpi(name, parts(k).match, 'once'))
                hit = parts(k);
                break;
            end
        end
        if isempty(hit)
            lines{end+1} = sprintf(['%s: not in the parts catalog. Ask the user for its ' ...
                'supply voltage and pass it as the peripheral''s voltage field.'], name); %#ok<AGROW>
            continue;
        end
        facts = {};
        if ~isempty(hit.supply)
            facts{end+1} = sprintf('supply %g-%gV', hit.supply(1), hit.supply(2)); %#ok<AGROW>
        end
        if hit.sendsSignals
            if isempty(hit.signalLevel)
                facts{end+1} = 'sends signals at its supply voltage'; %#ok<AGROW>
            else
                facts{end+1} = sprintf('sends %gV signals', hit.signalLevel); %#ok<AGROW>
            end
        end
        if hit.needsDriver
            facts{end+1} = 'needs a transistor or driver, never a bare GPIO pin'; %#ok<AGROW>
        end
        if isempty(facts)
            lines{end+1} = sprintf('%s: %s', name, hit.note); %#ok<AGROW>
        else
            lines{end+1} = sprintf('%s: %s. %s', name, strjoin(facts, '; '), hit.note); %#ok<AGROW>
        end
    end
end

function fields = powerFields(pinMap)
    % One pin-map field per power net (3V3, 5V, VIN, ...) plus the first GND.
    names = fieldnames(pinMap.pins)';
    shown = regexprep(regexprep(names, '^x(?=\d)', ''), '_[LRBTM]\d*$', '');
    isPower = ~cellfun(@isempty, regexp(shown, '^(3V3$|5V$|VUSB|VBUS|VSYS|VIN|RAW|VCC|GND)', 'once'));
    [~, first] = unique(shown(isPower), 'stable');
    powerNames = names(isPower);
    fields = powerNames(first);
end

function s = whereSummary(pinMap, boardInfo, pinList)
    % "row d: D13 1st from USB, D12 2nd from USB | row h: ..." for the
    % listed pins, grouped by header in header order.
    [locs, sides] = pinLocationText(pinMap, boardInfo);
    fields = cellfun(@(n) fieldFor(n, pinMap), pinList, 'UniformOutput', false);
    fields = fields(~cellfun(@isempty, fields));
    groups = {};
    for sd = sides
        entries = {};
        group = '';
        for k = 1:numel(sd.pins)
            f = sd.pins{k};
            if any(strcmp(fields, f))
                loc = locs(f);
                group = loc.group;
                name = regexprep(regexprep(f, '^x(?=\d)', ''), '_[LRBTM]\d*$', '');
                entries{end+1} = sprintf('%s %s', name, loc.short); %#ok<AGROW>
            end
        end
        if ~isempty(entries)
            groups{end+1} = sprintf('%s: %s', group, strjoin(entries, ', ')); %#ok<AGROW>
        end
    end
    s = strjoin(groups, ' | ');
end

function f = fieldFor(name, pinMap)
    % Pin-map field for a pin name or alias ('' if it isn't on the headers).
    name = char(name);
    if isfield(pinMap, 'pinAliases')
        fn = matlab.lang.makeValidName(name);
        if isfield(pinMap.pinAliases, fn)
            name = pinMap.pinAliases.(fn);
        end
    end
    f = regexprep(name, '^(\d)', 'x$1');
    if ~isfield(pinMap.pins, f)
        f = '';
    end
end

function sorted = sortPins(pins)
    % Order by prefix (D, A, GP) and number.
    prefix = regexp(pins, '^[A-Z]+', 'match', 'once');
    num = str2double(regexp(pins, '\d+$', 'match', 'once'));
    [~, rank] = ismember(prefix, {'D', 'GP', 'A'});
    [~, order] = sortrows([rank(:), num(:)]);
    sorted = pins(order);
end

function s = compactPins(pins)
    % "D2, D3, D4, D9" -> "D2-D4, D9".
    if isempty(pins)
        s = 'none';
        return;
    end
    prefix = regexp(pins, '^[A-Z]+', 'match', 'once');
    num = str2double(regexp(pins, '\d+$', 'match', 'once'));
    groups = {};
    k = 1;
    while k <= numel(pins)
        j = k;
        while j < numel(pins) && strcmp(prefix{j+1}, prefix{k}) && num(j+1) == num(j) + 1
            j = j + 1;
        end
        if j > k
            groups{end+1} = sprintf('%s-%s', pins{k}, pins{j}); %#ok<AGROW>
        else
            groups{end+1} = pins{k}; %#ok<AGROW>
        end
        k = j + 1;
    end
    s = strjoin(groups, ', ');
end

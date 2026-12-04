function htmlPath = generateBreadboardDiagram(boardName, peripherals, options)
%generateBreadboardDiagram Generate a breadboard wiring diagram as HTML/SVG.
%   htmlPath = generateBreadboardDiagram(boardName, peripherals)
%
%   The board is drawn entirely from its pin map. Boards whose registry
%   formFactor is "dip" straddle the center channel; "shield" boards (header
%   sockets, e.g. Uno, Mega) sit below the breadboard and connect with
%   male-to-male jumper wires; "module" boards (male header pins, too wide to
%   leave free holes on both sides, e.g. ESP32 DevKits, MKR) also sit below it
%   and connect with female-to-male jumper wires.

arguments
    boardName (1,1) string
    peripherals (1,:) struct
    options.warnings (1,:) cell = {}
    options.title (1,1) string = ""
    options.outputDir (1,1) string = defaultOutputDir()
    options.display (1,1) logical = true
    options.railPairs (1,1) double {mustBeMember(options.railPairs,[1 2])} = 1
end

skillDir = fileparts(fileparts(mfilename('fullpath')));
assetsDir = fullfile(skillDir, 'assets');

registry = jsondecode(fileread(fullfile(assetsDir, 'board-registry.json')));
if ~isfield(registry, boardName)
    error('generateBreadboardDiagram:unknownBoard', ...
        'Board "%s" not found in board-registry.json.', boardName);
end
boardInfo = registry.(boardName);
pinMapPath = fullfile(assetsDir, 'pin-maps', boardInfo.family, ...
    lower(char(boardName)) + ".json");
pinMap = jsondecode(fileread(pinMapPath));
peripherals = normalizeLegacySpiNames(peripherals);
peripherals = validatePeripherals(peripherals);
catalog = jsondecode(fileread(fullfile(assetsDir, 'peripherals.json')));
checks = wiringSafetyChecks(peripherals, pinMap, boardInfo, catalog.parts);
reportUnsafeWiring(checks);

formFactor = 'dip';
if isfield(boardInfo, 'formFactor')
    formFactor = boardInfo.formFactor;
end
isShield = any(strcmp(formFactor, {'shield', 'module'}));    % drawn beside the breadboard
isModule = strcmp(formFactor, 'module');                     % male header pins
landmarks = struct('rowStart', 'antenna', 'rowEnd', 'USB');
if isfield(boardInfo, 'landmarks')
    landmarks = boardInfo.landmarks;
end

% --- Supply nets: each distinct power pin gets its own + rail ---
% Two different supplies (e.g. 3V3 and 5V) on one rail would short them.
supplyNets = {};
for p = 1:numel(peripherals)
    for c = 1:numel(peripherals(p).connections)
        conn = peripherals(p).connections(c);
        if strcmp(conn.role, 'power') && ~strcmp(conn.boardPin, '~')
            net = pinDisplayName(char(resolvePinAlias(conn.boardPin, pinMap)));
            if ~any(strcmp(supplyNets, net))
                supplyNets{end+1} = net; %#ok<AGROW>
            end
        end
    end
end
if numel(supplyNets) > 2
    error('generateBreadboardDiagram:tooManySupplies', ...
        ['This circuit uses %d different supplies (%s), but a breadboard has only two + ' ...
        'rails, and sharing a rail would short them. Draw it as two diagrams, or power ' ...
        'parts that accept the same voltage from the same pin.'], ...
        numel(supplyNets), strjoin(supplyNets, ', '));
end
nRailPairs = options.railPairs;
if numel(supplyNets) == 2
    nRailPairs = 2;
end

% --- Pin order per side, pin locations, and the rows a dip board sits in ---
[pinLocs, sides, dipRowSel] = pinLocationText(pinMap, boardInfo);
nLeft = sides(1).total;
nRight = sides(2).total;
nPinsMax = max(nLeft, nRight);

% --- Layout constants ---
CS = 38;
RS = 38;
ML = 90;
BOARD_START = 3;
boardEnd = BOARD_START + nPinsMax - 1;
colX = @(c) ML + (c - 1) * CS;

% Row Y positions
if nRailPairs == 2
    ry = struct('topNeg', 56, 'topPos', 84);
    aY = ry.topPos + 32;
else
    aY = 60;
end
ry.a = aY;
ry.b = aY + RS;
ry.c = aY + 2*RS;
ry.d = aY + 3*RS;
ry.e = aY + 4*RS;
chanTop = ry.e + 18;
chanBot = chanTop + 26;
ry.f = chanBot + 10;
ry.g = ry.f + RS;
ry.h = ry.g + RS;
ry.i = ry.h + RS;
ry.j = ry.i + RS;
ry.botNeg = ry.j + 36;
ry.botPos = ry.botNeg + 30;

boardTopY = ry.(dipRowSel.top) - 16;
boardBotY = ry.(dipRowSel.bottom) + 16;

bbLeft = 55;
bbTop = aY - 30;
if nRailPairs == 2
    bbTop = ry.topNeg - 18;
end
bbBot = ry.botPos + 22;

% Shield board footprint (below the breadboard); vertical extent set later
shieldBox = struct('left', 0, 'right', 0, 'top', 0, 'bot', 0, 'nH', 0, 'vertX', []);
if isShield
    nH = max(nRight, nLeft + 1);
    xLastH = colX(BOARD_START + nH - 1);
    nExtra = numel(sides) - 2;
    shieldBox.nH = nH;
    shieldBox.vertX = xLastH + 40 + (0:nExtra-1) * 30;
    shieldBox.left = colX(BOARD_START) - 30;
    if nExtra > 0
        shieldBox.right = shieldBox.vertX(end) + 50;
    else
        shieldBox.right = xLastH + 30;
    end
end

% --- Place peripherals in top half, right of board ---
PERI_GAP = 3;
if isShield
    periStartCol = BOARD_START;
else
    periStartCol = boardEnd + PERI_GAP;
end
periPlacements = struct([]);
nextCol = periStartCol;
for p = 1:numel(peripherals)
    nPins = numel(peripherals(p).connections);
    nCols = nPins;
    if isResistorName(peripherals(p).name)
        nCols = max(nCols, 4);
    elseif isLedName(peripherals(p).name)
        nCols = max(nCols, 3);
    end
    startC = nextCol;
    endC = startC + nCols - 1;
    periPlacements(p).startCol = startC;
    periPlacements(p).endCol = endC;
    periPlacements(p).pinRow = 'c';
    periPlacements(p).pinY = ry.c;

    % Chain peripherals that share a breadboard column (bridge pins)
    chainToNext = false;
    if p < numel(peripherals)
        thisConns = peripherals(p).connections;
        nextConns = peripherals(p+1).connections;
        lastBoardPin = char(thisConns(numel(thisConns)).boardPin);
        firstBoardPin = char(nextConns(1).boardPin);
        if strcmp(lastBoardPin, '~') && strcmp(firstBoardPin, '~')
            chainToNext = true;
        end
    end
    if chainToNext
        nextCol = endC;
    else
        nextCol = endC + 2;
    end
end

% Offset chain-follower peripherals to row b for visual separation
for p = 2:numel(periPlacements)
    if periPlacements(p).startCol <= periPlacements(p-1).endCol
        periPlacements(p).pinRow = 'b';
        periPlacements(p).pinY = ry.b;
    end
end

% --- Breadboard holes: every wire end gets a hole of its own ---
% A part's legs, and a dip board's body, already fill some holes; wires
% take the nearest free hole in the same 5-hole strip.
holeUse = containers.Map('KeyType', 'char', 'ValueType', 'any');
legRow = cell(1, numel(peripherals));
for p = 1:numel(peripherals)
    if isResistorName(peripherals(p).name) || isLedName(peripherals(p).name)
        legRow{p} = periPlacements(p).pinRow;
    else
        legRow{p} = 'b';
    end
end
if ~isShield
    letters = 'abcdefghij';
    covered = [letters(find(letters == dipRowSel.top):5), letters(6:find(letters == dipRowSel.bottom))];
    for bc = BOARD_START:boardEnd
        markHole(holeUse, bc, covered);
    end
end
stripLinks = struct('x', {}, 'y1', {}, 'y2', {});

% --- Wire color map ---
colorMap = struct( ...
    'signal', '#FF8C0D', 'power', '#E1260C', 'ground', '#7A7A7A', ...
    'i2c_sda', '#3380D9', 'i2c_scl', '#8C40BF', ...
    'spi_clk', '#D4A017', 'spi_sdo', '#3380D9', 'spi_sdi', '#D9338C', ...
    'spi_cs', '#8C40BF', 'spi_dc', '#17A2B8', 'spi_rst', '#B5651D', 'pwm', '#1AA673');

% --- Pre-compute peripheral column map from original pin order ---
periColMap = containers.Map('KeyType', 'char', 'ValueType', 'double');
for p = 1:numel(peripherals)
    origConns = peripherals(p).connections;
    nPins = numel(origConns);
    nCols = periPlacements(p).endCol - periPlacements(p).startCol + 1;
    for c = 1:nPins
        key = sprintf('%d_%s', p, char(origConns(c).peripheralPin));
        if nPins == 2 && nCols > 2
            if c == 1
                periColMap(key) = periPlacements(p).startCol;
            else
                periColMap(key) = periPlacements(p).endCol;
            end
        else
            periColMap(key) = periPlacements(p).startCol + c - 1;
        end
    end
end

for p = 1:numel(peripherals)
    % A module's pins sit in row b and its board covers row a above them
    covers = legRow{p};
    if ~(isResistorName(peripherals(p).name) || isLedName(peripherals(p).name))
        covers = 'ab';
    end
    for c = 1:numel(peripherals(p).connections)
        key = sprintf('%d_%s', p, char(peripherals(p).connections(c).peripheralPin));
        markHole(holeUse, periColMap(key), covers);
    end
end

% Free holes beside each dip header: how many wires one board pin can take
letters = 'abcdefghij';
sideCapacity = struct('left', find(letters == dipRowSel.top) - 1, ...
    'right', 10 - find(letters == dipRowSel.bottom));
sigUses = containers.Map('KeyType', 'char', 'ValueType', 'any');

% --- Resolve all connections and build wire list ---
wireList = struct([]);
wireIdx = 0;
usedRailPins = containers.Map('KeyType', 'char', 'ValueType', 'double');

for p = 1:numel(peripherals)
    conns = sortConnectionsByRole(peripherals(p).connections);
    for c = 1:numel(conns)
        conn = conns(c);

        % Skip bridge pins (no board connection)
        if strcmp(conn.boardPin, '~')
            continue;
        end

        roleKey = strrep(conn.role, '-', '_');
        if isfield(colorMap, roleKey)
            wColor = colorMap.(roleKey);
        else
            wColor = '#FF8C0D';
        end

        pinName = resolvePinAlias(conn.boardPin, pinMap);
        pf = safeFieldName(pinName);
        if ~isfield(pinMap.pins, pf)
            error('generateBreadboardDiagram:unknownPin', ...
                'Board "%s" has no pin "%s" (%s on %s). Valid pins: %s', ...
                boardName, char(conn.boardPin), char(conn.peripheralPin), ...
                peripherals(p).name, strjoin(fieldnames(pinMap.pins), ', '));
        end
        pinInfo = pinMap.pins.(pf);
        pinCol = BOARD_START + pinInfo.row - 1;
        colKey = sprintf('%d_%s', p, char(conn.peripheralPin));
        periCol = periColMap(colKey);

        isTopPin = strcmp(pinInfo.side, 'left');

        wireIdx = wireIdx + 1;
        w = struct('color', wColor, 'role', conn.role, ...
            'boardPin', pinDisplayName(char(pinName)), ...
            'peripheralPin', char(conn.peripheralPin), ...
            'periName', peripherals(p).name, ...
            'periIdx', p, 'pinField', pf, 'pinName', char(pinName), ...
            'pinCol', pinCol, 'periCol', periCol, ...
            'isTopPin', isTopPin, 'pinRow', pinInfo.row, ...
            'pinSide', pinInfo.side, 'type', '', 'railY', 0, 'rail', '', 'lane', 0, 'sideLane', 0, ...
            'srcPeriIdx', 0, 'srcPeriCol', 0, 'srcName', '', 'srcPin', '');

        if strcmp(conn.role, 'power') || strcmp(conn.role, 'ground')
            w.rail = railName(conn.role, pinDisplayName(char(pinName)), supplyNets);
            if strcmp(w.rail, 'top +')
                w.railY = ry.topPos;
            elseif strcmp(conn.role, 'power')
                w.railY = ry.botPos;
            else
                w.railY = ry.botNeg;
            end
            pinKey = char(pinName);
            if strcmp(conn.role, 'power')
                pinKey = ['net_' pinDisplayName(char(pinName))];
            end
            if ~usedRailPins.isKey(pinKey)
                usedRailPins(pinKey) = wireIdx;
                w.type = 'pin_to_rail';
                wireList = [wireList, w]; %#ok<AGROW>
                % Also add a rail-to-peripheral wire for this peripheral
                w2 = w;
                w2.type = 'rail_to_peri';
                wireIdx = wireIdx + 1;
                wireList = [wireList, w2]; %#ok<AGROW>
            else
                w.type = 'rail_to_peri';
                wireList = [wireList, w]; %#ok<AGROW>
            end
        else
            w.type = 'pin_to_peri';
            sigKey = char(pinName);
            if isKey(sigUses, sigKey)
                prev = sigUses(sigKey);
                onStrip = ~isShield && any(strcmp(pinInfo.side, {'left', 'right'}));
                if ~onStrip || prev.count >= sideCapacity.(pinInfo.side)
                    % No second socket/hole for this pin: carry the signal on
                    % from the part already wired to it.
                    w.type = 'peri_to_peri';
                    w.srcPeriIdx = prev.periIdx;
                    w.srcPeriCol = prev.periCol;
                    w.srcName = prev.periName;
                    w.srcPin = prev.peripheralPin;
                end
                % Daisy-chain: the next part sharing this pin starts from this one
                prev.count = prev.count + 1;
                prev.periIdx = p;
                prev.periCol = periCol;
                prev.periName = peripherals(p).name;
                prev.peripheralPin = char(conn.peripheralPin);
                sigUses(sigKey) = prev;
            else
                sigUses(sigKey) = struct('count', 1, 'periIdx', p, 'periCol', periCol, ...
                    'periName', peripherals(p).name, 'peripheralPin', char(conn.peripheralPin));
            end
            wireList = [wireList, w]; %#ok<AGROW>
        end
    end
end

% Verify: wire destination columns fall within peripheral footprints
for wi = 1:numel(wireList)
    w = wireList(wi);
    if any(strcmp(w.type, {'rail_to_peri', 'pin_to_peri', 'peri_to_peri'}))
        pp = periPlacements(w.periIdx);
        if w.periCol < pp.startCol || w.periCol > pp.endCol
            warning('generateBreadboardDiagram:wireEndpoint', ...
                'Wire %d (%s -> %s %s) targets col %d outside peripheral [%d,%d].', ...
                wi, w.boardPin, w.periName, w.peripheralPin, w.periCol, pp.startCol, pp.endCol);
        end
    end
end

% --- Shield: jumper lanes between breadboard and board, then board extent ---
sideRightExit = numel(sides) > 2;
nLanes = 0;
nSideLanes = 0;
for wi = 1:numel(wireList)
    w = wireList(wi);
    if ~isShield || strcmp(w.type, 'rail_to_peri')
        continue;
    end
    if strcmp(w.type, 'pin_to_peri')
        nLanes = nLanes + 1;
        wireList(wi).lane = nLanes;
    end
    if sideRightExit && ~any(strcmp(w.pinSide, {'left', 'right'}))
        nSideLanes = nSideLanes + 1;
        wireList(wi).sideLane = nSideLanes;
    end
end
LANE_GAP = 10;
if isShield
    nVert = 0;
    for s = 3:numel(sides)
        nVert = max(nVert, sides(s).total);
    end
    shieldBox.top = bbBot + 64 + max(nLanes, 1) * LANE_GAP;
    shieldBox.bot = shieldBox.top + max(230, 140 + nVert * 20);
end
sideExitX = @(k) shieldBox.right + 14 + (k - 1) * 9;

% --- Pin geometry (positions, labels, counting text) ---
layout = struct('colX', colX, 'ry', ry, 'CS', CS, 'boardStart', BOARD_START, ...
    'boardEnd', boardEnd, 'boardTopY', boardTopY, 'boardBotY', boardBotY, ...
    'shieldBox', shieldBox);
pinGeo = computePinGeometry(sides, isShield, layout, pinLocs, dipRowSel);

% Breadboard width: peripherals, shield board, and side-exit lanes
totalCols = max(nextCol, 30);
rightExtent = 0;
if isShield
    rightExtent = shieldBox.right + 20;
    if nSideLanes > 0
        rightExtent = sideExitX(nSideLanes) + 20;
    end
end
totalCols = max(totalCols, ceil((rightExtent - 30 - ML) / CS) + 1);
if max(nextCol, ceil((rightExtent - 30 - ML) / CS) + 1) > 30
    checks(end+1) = struct('severity', 'info', 'text', sprintf(['This layout uses %d breadboard ' ...
        'columns, so it needs a full-size breadboard (a half-size one has 30). Some full-size ' ...
        'breadboards split each power rail in the middle (a gap in the red and blue lines); ' ...
        'if yours does, bridge each rail''s halves with a short wire.'], totalCols));
end

svgW = colX(totalCols) + 60;
svgH = ry.botPos + 60;
if isShield
    svgW = max(svgW, rightExtent + 60);
    svgH = shieldBox.bot + 140;
end

% --- Build SVG ---
svg = {};
svg{end+1} = sprintf(['<svg viewBox="0 0 %d %d" width="100%%" preserveAspectRatio="xMidYMid meet" ' ...
    'style="display:block; max-height:78vh" xmlns="http://www.w3.org/2000/svg" font-family="system-ui, sans-serif">'], ...
    svgW, svgH);
svg{end+1} = '<defs><filter id="sh"><feDropShadow dx="0" dy="2" stdDeviation="2" flood-color="#000" flood-opacity="0.25"/></filter></defs>';

% Breadboard body
bbRight = colX(totalCols) + 30;
svg{end+1} = sprintf('<rect x="%d" y="%d" width="%d" height="%d" rx="10" fill="#f0ebe0" filter="url(#sh)"/>', ...
    bbLeft, bbTop, bbRight - bbLeft, bbBot - bbTop);

% Column numbers (top and bottom)
for edge = [bbTop - 2, bbBot + 16]
    for c = 1:totalCols
        svg{end+1} = sprintf('<text x="%d" y="%d" font-size="10" fill="#aaa" text-anchor="middle" font-weight="600">%d</text>', ...
            colX(c), edge, c); %#ok<AGROW>
    end
end
if isShield
    if isModule
        noteText = 'Wires from the board = female-to-male jumper wires from its header pins to the breadboard';
    else
        noteText = 'Wires from the board = male-to-male jumper wires from its header sockets to the breadboard';
    end
else
    noteText = 'Arcing wires in the diagram = jumper wires that go over the board';
end
svg{end+1} = sprintf('<text x="%d" y="%d" font-size="10" fill="#7a8a9e" text-anchor="middle" font-style="italic">%s</text>', ...
    round((bbLeft+bbRight)/2), bbBot + 32, noteText);

% Top rails (if 2 pairs)
if nRailPairs == 2
    svg = [svg, drawRail(bbLeft+15, bbRight-15, ry.topNeg, '#2255cc', char(hex2dec('2212')))];
    svg = [svg, drawRail(bbLeft+15, bbRight-15, ry.topPos, '#cc2222', '+')];
    if numel(supplyNets) < 2
        svg{end+1} = sprintf(['<text x="%d" y="%d" font-size="10" fill="#7a8a9e" ' ...
            'text-anchor="middle" font-style="italic">top rails: not connected</text>'], ...
            round((bbLeft + bbRight) / 2), ry.topNeg - 6);
    else
        svg{end+1} = sprintf(['<text x="%d" y="%d" font-size="10" fill="#cc2222" ' ...
            'text-anchor="middle" font-weight="700">top rail + = %s  |  bottom rail + = %s ' ...
            '(keep them separate)</text>'], round((bbLeft + bbRight) / 2), ry.topNeg - 6, ...
            supplyNets{2}, supplyNets{1});
    end
end

% Row areas
topHalfY = ry.a - 12;
topHalfH = ry.e - ry.a + 24;
svg{end+1} = sprintf('<rect x="%d" y="%d" width="%d" height="%d" rx="4" fill="#e5e0d5" opacity="0.6"/>', ...
    bbLeft+15, topHalfY, bbRight-bbLeft-30, topHalfH);

svg{end+1} = sprintf('<rect x="%d" y="%d" width="%d" height="%d" rx="3" fill="#c8c0b0"/>', ...
    bbLeft+15, chanTop, bbRight-bbLeft-30, chanBot-chanTop);
svg{end+1} = sprintf('<text x="%d" y="%d" font-size="10" fill="#999" text-anchor="middle" letter-spacing="1">CENTER CHANNEL</text>', ...
    round((bbLeft+bbRight)/2), round((chanTop+chanBot)/2)+4);

botHalfY = ry.f - 12;
botHalfH = ry.j - ry.f + 24;
svg{end+1} = sprintf('<rect x="%d" y="%d" width="%d" height="%d" rx="4" fill="#e5e0d5" opacity="0.6"/>', ...
    bbLeft+15, botHalfY, bbRight-bbLeft-30, botHalfH);

% Bottom rails (always present)
svg = [svg, drawRail(bbLeft+15, bbRight-15, ry.botNeg, '#2255cc', char(hex2dec('2212')))];
svg = [svg, drawRail(bbLeft+15, bbRight-15, ry.botPos, '#cc2222', '+')];

% Row labels (both sides)
rowLetters = {'a','b','c','d','e','f','g','h','i','j'};
rowYs = [ry.a ry.b ry.c ry.d ry.e ry.f ry.g ry.h ry.i ry.j];
for r = 1:10
    svg{end+1} = sprintf('<text x="%d" y="%d" font-size="13" fill="#999" font-weight="700">%s</text>', ...
        bbLeft+2, rowYs(r)+4, rowLetters{r}); %#ok<AGROW>
    svg{end+1} = sprintf('<text x="%d" y="%d" font-size="13" fill="#999" font-weight="700">%s</text>', ...
        bbRight+4, rowYs(r)+4, rowLetters{r}); %#ok<AGROW>
end

% Hole dots for active columns
periCols = [];
for pp = 1:numel(periPlacements)
    periCols = [periCols, periPlacements(pp).startCol:periPlacements(pp).endCol]; %#ok<AGROW>
end
if isShield
    activeTopCols = unique(periCols);
    activeBotCols = [];
else
    activeTopCols = unique([BOARD_START:boardEnd, periCols]);
    activeBotCols = BOARD_START:boardEnd;
end
for ac = activeTopCols
    for ri = 1:5
        svg{end+1} = sprintf('<circle cx="%d" cy="%d" r="2.5" fill="#c5bfb0" opacity="0.45"/>', ...
            colX(ac), rowYs(ri)); %#ok<AGROW>
    end
end
for ac = activeBotCols
    for ri = 6:10
        svg{end+1} = sprintf('<circle cx="%d" cy="%d" r="2.5" fill="#c5bfb0" opacity="0.45"/>', ...
            colX(ac), rowYs(ri)); %#ok<AGROW>
    end
end

% --- Board component ---
if isShield
    svg = [svg, drawShieldBoard(boardName, shieldBox, sides, pinGeo, landmarks)];
else
    svg = [svg, drawDipBoard(boardName, layout, landmarks)];
end

% Board pins and labels
geoKeys = pinGeo.keys;
for k = 1:numel(geoKeys)
    g = pinGeo(geoKeys{k});
    svg{end+1} = sprintf('<circle cx="%d" cy="%d" r="4.5" fill="#E2BE84" stroke="#c0a060" stroke-width="0.7"/>', ...
        g.x, g.y); %#ok<AGROW>
    svg{end+1} = sprintf('<text x="%d" y="%d" font-size="%d" fill="#bbb" text-anchor="%s" font-weight="500">%s</text>', ...
        g.labelX, g.labelY, g.labelSize, g.labelAnchor, pinDisplayName(geoKeys{k})); %#ok<AGROW>
end
if ~isShield
    % Unlabeled sockets for header positions with no mapped pin
    stripY = [ry.(dipRowSel.top), ry.(dipRowSel.bottom)];
    for s = 1:2
        for r = setdiff(1:sides(s).total, sides(s).rows)
            svg{end+1} = sprintf('<circle cx="%d" cy="%d" r="4.5" fill="#E2BE84" stroke="#c0a060" stroke-width="0.7"/>', ...
                colX(BOARD_START + r - 1), stripY(s)); %#ok<AGROW>
        end
    end
end

% --- Counting badges (non-overlapping via tier assignment per side) ---
badgeItems = struct('x', {}, 'y0', {}, 'dir', {}, 'side', {}, 'color', {}, 'text', {});
seenPins = {};
for wi = 1:numel(wireList)
    w = wireList(wi);
    g = pinGeo(w.pinField);
    if isnan(g.badgeY0) || any(strcmp(seenPins, w.pinField))
        continue;
    end
    seenPins{end+1} = w.pinField; %#ok<AGROW>
    badgeItems(end+1) = struct('x', g.x, 'y0', g.badgeY0, 'dir', g.badgeDir, ...
        'side', g.side, 'color', w.color, 'text', g.countText); %#ok<AGROW>
end

TIER_H = 22;
BADGE_W = 110;
if ~isempty(badgeItems)
    BADGE_W = max(BADGE_W, round(max(cellfun(@numel, {badgeItems.text})) * 5.6 + 8));
end
for sideName = unique({badgeItems.side})
    idx = find(strcmp({badgeItems.side}, sideName{1}));
    [~, ord] = sort([badgeItems(idx).x]);
    idx = idx(ord);
    tiers = assignTiers([badgeItems(idx).x], BADGE_W);
    for i = 1:numel(idx)
        bi = badgeItems(idx(i));
        badgeY = bi.y0 + bi.dir * (tiers(i) - 1) * TIER_H;
        svg{end+1} = sprintf('<rect x="%d" y="%d" width="%d" height="20" rx="5" fill="%s" fill-opacity="0.1" stroke="%s" stroke-width="1"/>', ...
            bi.x - BADGE_W/2, badgeY - 14, BADGE_W, bi.color, bi.color); %#ok<AGROW>
        svg{end+1} = sprintf('<text x="%d" y="%d" font-size="10" fill="%s" text-anchor="middle" font-weight="700">%s</text>', ...
            bi.x, badgeY, bi.color, bi.text); %#ok<AGROW>
    end
end

% Color connected pin labels
for wi = 1:numel(wireList)
    w = wireList(wi);
    g = pinGeo(w.pinField);
    displayName = pinDisplayName(w.pinField);
    svg{end+1} = sprintf('<text x="%d" y="%d" font-size="%d" fill="%s" text-anchor="%s" font-weight="700">%s</text>', ...
        g.labelX, g.labelY, g.labelSize + 1, w.color, g.labelAnchor, displayName); %#ok<AGROW>
end

% --- Wires (drawn first so they render behind peripheral boxes) ---
stepNum = 0;
steps = {};
wireSvg = {};
wireEndDots = struct('x', {}, 'y', {}, 'color', {});
for wi = 1:numel(wireList)
    w = wireList(wi);
    g = pinGeo(w.pinField);
    stepNum = stepNum + 1;
    cx1 = g.x;
    cx2 = colX(w.periCol);
    isStrip = strcmp(g.kind, 'strip');
    finder = sprintf('Find %s: %s.', w.boardPin, g.finderText);
    if isStrip && any(strcmp(w.type, {'pin_to_rail', 'pin_to_peri'}))
        % Hole beside the board pin, in the pin's own strip
        if w.isTopPin
            [holeRow, holeY] = takeHole(holeUse, w.pinCol, g.rowLetter, 'abcde', ry, w.boardPin);
        else
            [holeRow, holeY] = takeHole(holeUse, w.pinCol, g.rowLetter, 'fghij', ry, w.boardPin);
        end
    end
    % Off-breadboard sources: shield header sockets, or loose pins on a dip board
    jumperNote = '';
    if startsWith(w.pinSide, 'icsp')
        % The ICSP/SPI header has male pins, unlike the socket headers
        offBoardSrc = sprintf('the <strong>%s</strong> pin of the %s', w.boardPin, ...
            regexprep(g.finderText, '^pin \d+ of the | \(pin 1.*$', ''));
        jumperNote = ' (female-to-male jumper: these header pins are male)';
    elseif isModule
        offBoardSrc = sprintf('the <strong>%s</strong> pin on the board', w.boardPin);
        jumperNote = ' (female-to-male jumper)';
    elseif isShield
        offBoardSrc = sprintf('the <strong>%s</strong> socket on the board', w.boardPin);
        jumperNote = ' (male-to-male jumper)';
    else
        offBoardSrc = sprintf('board pin <strong>%s</strong>', w.boardPin);
    end

    switch w.type
        case 'pin_to_rail'
            toTop = strcmp(w.rail, 'top +');
            if toTop && ~(isStrip && w.isTopPin)
                % Up to the top rail along the left margin, clear of the parts
                if isStrip
                    srcY = holeY;
                    srcHole = sprintf('hole <strong>%s%d</strong>', holeRow, w.pinCol);
                else
                    srcY = g.y;
                    srcHole = offBoardSrc;
                end
                rcx = colX(2);
                if isShield
                    exitY = shieldBox.top - 6;
                    pathD = sprintf('M %d %d L %d %d L %d %d L %d %d', ...
                        cx1, srcY, cx1, exitY, rcx, exitY, rcx, w.railY);
                else
                    pathD = sprintf('M %d %d L %d %d L %d %d', ...
                        cx1, srcY, rcx, srcY, rcx, w.railY);
                end
                badgeX = rcx;
                badgeY = round((ry.a + w.railY) / 2) + 20;
                railX = rcx;
            elseif isStrip && w.isTopPin && toTop
                srcY = holeY;
                srcHole = sprintf('hole <strong>%s%d</strong>', holeRow, w.pinCol);
                pathD = sprintf('M %d %d L %d %d', cx1, srcY, cx1, w.railY);
                badgeX = cx1;
                badgeY = round((srcY + w.railY) / 2);
                railX = cx1;
            elseif isStrip && w.isTopPin
                srcY = holeY;
                srcHole = sprintf('hole <strong>%s%d</strong>', holeRow, w.pinCol);
                routeCol = 1;
                rcx = colX(routeCol);
                % Up into the gap above row a, then along it: no holes there
                laneY = ry.a - 16;
                pathD = sprintf('M %d %d L %d %d L %d %d L %d %d', ...
                    cx1, srcY, cx1, laneY, rcx, laneY, rcx, w.railY);
                badgeX = rcx;
                badgeY = round((srcY + w.railY) / 2);
                railX = rcx;
            elseif isStrip
                srcY = holeY;
                srcHole = sprintf('hole <strong>%s%d</strong>', holeRow, w.pinCol);
                pathD = sprintf('M %d %d L %d %d', cx1, srcY, cx1, w.railY);
                badgeX = cx1;
                badgeY = round((srcY + w.railY) / 2);
                railX = cx1;
            elseif strcmp(g.exitDir, 'right')
                srcY = g.y;
                srcHole = offBoardSrc;
                railX = sideExitX(w.sideLane);
                pathD = sprintf('M %d %d L %d %d L %d %d', ...
                    cx1, srcY, railX, srcY, railX, w.railY);
                badgeX = railX;
                badgeY = round((srcY + w.railY) / 2);
            else
                srcY = g.y;
                srcHole = offBoardSrc;
                railX = cx1;
                pathD = sprintf('M %d %d L %d %d', cx1, srcY, cx1, w.railY);
                badgeX = cx1;
                if isShield
                    badgeY = round((shieldBox.top + w.railY) / 2);
                else
                    badgeY = round((srcY + w.railY) / 2);
                end
            end
            destLabel = railLabel(w.rail, nRailPairs);
            wireSvg = [wireSvg, drawWire(pathD, w.color, stepNum, badgeX, badgeY)]; %#ok<AGROW>
            wireEndDots(end+1) = struct('x', cx1, 'y', srcY, 'color', w.color); %#ok<AGROW>
            wireEndDots(end+1) = struct('x', railX, 'y', w.railY, 'color', w.color); %#ok<AGROW>

            if strcmp(w.role, 'power')
                finder = strtrim([finder ' ' powerSourceNote(w.pinName, boardInfo)]);
            end
            steps{end+1} = buildStep(stepNum, w.color, srcHole, ...
                sprintf('<strong>%s</strong>%s', destLabel, jumperNote), finder); %#ok<AGROW>

        case 'rail_to_peri'
            [destRow, periY] = takeHole(holeUse, w.periCol, legRow{w.periIdx}, 'abcde', ry, w.periName);
            destHole = sprintf('%s%d', destRow, w.periCol);
            stripLinks(end+1) = struct('x', cx2, 'y1', ry.(legRow{w.periIdx}), 'y2', periY); %#ok<AGROW>
            pathD = sprintf('M %d %d L %d %d', cx2, w.railY, cx2, periY);
            badgeX = cx2;
            badgeY = round((w.railY + periY) / 2);
            wireSvg = [wireSvg, drawWire(pathD, w.color, stepNum, badgeX, badgeY)]; %#ok<AGROW>
            wireEndDots(end+1) = struct('x', cx2, 'y', w.railY, 'color', w.color); %#ok<AGROW>
            wireEndDots(end+1) = struct('x', cx2, 'y', periY, 'color', w.color); %#ok<AGROW>
            srcLabel = railLabel(w.rail, nRailPairs);
            steps{end+1} = buildStep(stepNum, w.color, ...
                sprintf('<strong>%s</strong>', srcLabel), ...
                sprintf('hole <strong>%s</strong>', destHole), ...
                sprintf('Powers %s %s via the rail.', w.periName, w.peripheralPin)); %#ok<AGROW>

        case 'peri_to_peri'
            [srcRow, srcY] = takeHole(holeUse, w.srcPeriCol, legRow{w.srcPeriIdx}, 'abcde', ry, w.srcName);
            [destRow, destY] = takeHole(holeUse, w.periCol, legRow{w.periIdx}, 'abcde', ry, w.periName);
            sx = colX(w.srcPeriCol);
            stripLinks(end+1) = struct('x', sx, 'y1', ry.(legRow{w.srcPeriIdx}), 'y2', srcY); %#ok<AGROW>
            stripLinks(end+1) = struct('x', cx2, 'y1', ry.(legRow{w.periIdx}), 'y2', destY); %#ok<AGROW>
            ctrlY = ry.a - 34;
            pathD = sprintf('M %d %d Q %d %d %d %d', sx, srcY, round((sx + cx2) / 2), ctrlY, cx2, destY);
            badgeX = round((sx + cx2) / 2);
            badgeY = round((ry.a + ctrlY) / 2);
            wireSvg = [wireSvg, drawWire(pathD, w.color, stepNum, badgeX, badgeY)]; %#ok<AGROW>
            wireEndDots(end+1) = struct('x', sx, 'y', srcY, 'color', w.color); %#ok<AGROW>
            wireEndDots(end+1) = struct('x', cx2, 'y', destY, 'color', w.color); %#ok<AGROW>
            steps{end+1} = buildStep(stepNum, w.color, ...
                sprintf('hole <strong>%s%d</strong>', srcRow, w.srcPeriCol), ...
                sprintf('hole <strong>%s%d</strong>', destRow, w.periCol), ...
                sprintf('Carries %s from %s %s on to %s %s.', w.boardPin, w.srcName, w.srcPin, ...
                w.periName, w.peripheralPin)); %#ok<AGROW>

        case 'pin_to_peri'
            [destRow, destY] = takeHole(holeUse, w.periCol, legRow{w.periIdx}, 'abcde', ry, w.periName);
            destHole = sprintf('%s%d', destRow, w.periCol);
            stripLinks(end+1) = struct('x', cx2, 'y1', ry.(legRow{w.periIdx}), 'y2', destY); %#ok<AGROW>
            jumpNote = '';
            if isStrip
                srcY = holeY;
                srcHole = sprintf('hole <strong>%s%d</strong>', holeRow, w.pinCol);
            else
                srcY = g.y;
                srcHole = offBoardSrc;
            end

            if isStrip && w.isTopPin
                % Arc over the holes in between, so it can't be read as
                % touching another wire's hole on the same row
                ctrlY = min(srcY, destY) - 36 - mod(wi, 3) * 10;
                pathD = sprintf('M %d %d Q %d %d %d %d', ...
                    cx1, srcY, round((cx1 + cx2) / 2), ctrlY, cx2, destY);
                badgeX = round((cx1 + cx2) / 2) + (mod(wi, 3) - 1) * 26;
                badgeY = round((min(srcY, destY) + ctrlY) / 2);
            elseif isShield
                laneY = shieldBox.top - 18 - (w.lane - 1) * LANE_GAP;
                if strcmp(g.exitDir, 'right')
                    sx = sideExitX(w.sideLane);
                    pathD = sprintf('M %d %d L %d %d L %d %d L %d %d L %d %d', ...
                        cx1, srcY, sx, srcY, sx, laneY, cx2, laneY, cx2, destY);
                else
                    pathD = sprintf('M %d %d L %d %d L %d %d L %d %d', ...
                        cx1, srcY, cx1, laneY, cx2, laneY, cx2, destY);
                end
                badgeX = cx2;
                badgeY = ry.e;
                jumpNote = jumperNote;
            else
                ctrlY = round((srcY + destY) / 2) - 40;
                pathD = sprintf('M %d %d Q %d %d %d %d', ...
                    cx1, srcY, round((cx1+cx2)/2), ctrlY, cx2, destY);
                badgeX = round((cx1 + cx2) / 2);
                badgeY = round((srcY + destY) / 2) - 20;
                jumpNote = ' (jumps over the board)';
            end
            wireSvg = [wireSvg, drawWire(pathD, w.color, stepNum, badgeX, badgeY)]; %#ok<AGROW>
            wireEndDots(end+1) = struct('x', cx1, 'y', srcY, 'color', w.color); %#ok<AGROW>
            wireEndDots(end+1) = struct('x', cx2, 'y', destY, 'color', w.color); %#ok<AGROW>

            steps{end+1} = buildStep(stepNum, w.color, srcHole, ...
                sprintf('hole <strong>%s</strong>%s', destHole, jumpNote), finder); %#ok<AGROW>
    end
end
svg = [svg, wireSvg];

% --- Peripheral rendering (drawn after wires so labels appear on top) ---
periLabels = struct('x', {}, 'y', {}, 'text', {}, 'fontSize', {}, 'fill', {}, 'fontWeight', {});
for p = 1:numel(peripherals)
    pp = periPlacements(p);
    origConns = peripherals(p).connections;
    nPins = numel(origConns);

    isLED = isLedName(peripherals(p).name);
    isResistor = isResistorName(peripherals(p).name);

    if isResistor && nPins >= 2
        % --- RESISTOR: horizontal body with color bands (physical style) ---
        col1Key = sprintf('%d_%s', p, char(origConns(1).peripheralPin));
        col2Key = sprintf('%d_%s', p, char(origConns(nPins).peripheralPin));
        rx1 = colX(periColMap(col1Key));
        rx2 = colX(periColMap(col2Key));
        resY = pp.pinY;
        resMidX = round((rx1 + rx2) / 2);
        span = abs(rx2 - rx1);

        bodyW = round(span * 0.47);
        bodyH = 22;
        bodyL = resMidX - round(bodyW / 2);
        bodyR = resMidX + round(bodyW / 2);
        bodyTop = resY - round(bodyH / 2);

        svg{end+1} = sprintf('<line x1="%d" y1="%d" x2="%d" y2="%d" stroke="#aaa" stroke-width="2.5"/>', ...
            rx1, resY, bodyL, resY); %#ok<AGROW>
        svg{end+1} = sprintf('<line x1="%d" y1="%d" x2="%d" y2="%d" stroke="#aaa" stroke-width="2.5"/>', ...
            bodyR, resY, rx2, resY); %#ok<AGROW>

        svg{end+1} = sprintf('<rect x="%d" y="%d" width="%d" height="%d" rx="4" fill="#d4a574" stroke="#b08850" stroke-width="1"/>', ...
            bodyL, bodyTop, bodyW, bodyH); %#ok<AGROW>

        % No value in the name: plain body, no bands (a warning asks the
        % user to check the part) rather than bands for a guessed value.
        resVal = parseOhms(peripherals(p).name);
        if ~isnan(resVal) && resVal > 0
            bandColors = resistorBandColors(resVal);
        else
            bandColors = {};
        end
        bandXs = round(linspace(bodyL + bodyW*0.12, bodyR - bodyW*0.12, 4));
        for bi = 1:numel(bandColors)
            svg{end+1} = sprintf('<rect x="%d" y="%d" width="4" height="%d" rx="1" fill="%s"/>', ...
                bandXs(bi), bodyTop, bodyH, bandColors{bi}); %#ok<AGROW>
        end

        svg{end+1} = sprintf('<circle cx="%d" cy="%d" r="4" fill="#ccc"/>', rx1, resY); %#ok<AGROW>
        svg{end+1} = sprintf('<circle cx="%d" cy="%d" r="4" fill="#ccc"/>', rx2, resY); %#ok<AGROW>

        if ~isnan(resVal) && resVal > 0
            labelText = sprintf('%s Resistor', formatOhms(resVal));
        else
            labelText = 'Resistor (value?)';
        end
        periLabels(end+1) = struct('x', resMidX, 'y', bodyTop - 6, ...
            'text', labelText, 'fontSize', 11, 'fill', '#d4a574', 'fontWeight', '700'); %#ok<AGROW>


    elseif isLED
        % --- LED: ellipse with glow effect (physical style) ---
        anodeX = 0; cathodeX = 0;
        for c = 1:nPins
            colKey = sprintf('%d_%s', p, char(origConns(c).peripheralPin));
            pcx = colX(periColMap(colKey));
            pinLabel = char(origConns(c).peripheralPin);
            if contains(pinLabel, {'Anode','+'}, 'IgnoreCase', true)
                anodeX = pcx;
            elseif contains(pinLabel, {'Cathode','-'}, 'IgnoreCase', true)
                cathodeX = pcx;
            else
                if c == 1, anodeX = pcx; else, cathodeX = pcx; end
            end
        end
        if anodeX == 0, anodeX = colX(pp.startCol); end
        if cathodeX == 0, cathodeX = colX(pp.endCol); end

        midX = round((anodeX + cathodeX) / 2);
        pinY = pp.pinY;
        ellipseY = pinY - 18;

        svg{end+1} = sprintf('<line x1="%d" y1="%d" x2="%d" y2="%d" stroke="#ccc" stroke-width="1.5"/>', ...
            anodeX, ellipseY + 14, anodeX, pinY); %#ok<AGROW>
        svg{end+1} = sprintf('<line x1="%d" y1="%d" x2="%d" y2="%d" stroke="#999" stroke-width="1.5"/>', ...
            cathodeX, ellipseY + 14, cathodeX, pinY); %#ok<AGROW>

        rxSize = max(22, round(abs(cathodeX - anodeX) / 2) + 4);
        svg{end+1} = sprintf('<ellipse cx="%d" cy="%d" rx="%d" ry="14" fill="#ff3333" fill-opacity="0.15" stroke="#ff5555" stroke-width="1.5"/>', ...
            midX, ellipseY, rxSize); %#ok<AGROW>
        svg{end+1} = sprintf('<ellipse cx="%d" cy="%d" rx="%d" ry="7" fill="#ff5555" fill-opacity="0.4"/>', ...
            midX, ellipseY, round(rxSize / 2)); %#ok<AGROW>

        periLabels(end+1) = struct('x', midX, 'y', ellipseY - 18, ...
            'text', 'LED', 'fontSize', 11, 'fill', '#ff7777', 'fontWeight', '700'); %#ok<AGROW>

        svg{end+1} = sprintf('<circle cx="%d" cy="%d" r="4" fill="#ff8888"/>', anodeX, pinY); %#ok<AGROW>
        svg{end+1} = sprintf('<circle cx="%d" cy="%d" r="4" fill="#999"/>', cathodeX, pinY); %#ok<AGROW>

        periLabels(end+1) = struct('x', anodeX, 'y', pinY + 17, ...
            'text', '+ (long leg)', 'fontSize', 9, 'fill', '#aaa', 'fontWeight', '600'); %#ok<AGROW>
        periLabels(end+1) = struct('x', cathodeX, 'y', pinY + 17, ...
            'text', [char(hex2dec('2212')) ' (short)'], 'fontSize', 9, 'fill', '#888', 'fontWeight', '600'); %#ok<AGROW>

    else
        % --- MODULE/SENSOR: blue box style ---
        bxL = colX(pp.startCol) - 12;
        bxR = colX(pp.endCol) + 12;
        bxTop = ry.a - 6;
        bxBot = ry.b + 16;
        svg{end+1} = sprintf('<rect x="%d" y="%d" width="%d" height="%d" rx="5" fill="#122a50" stroke="#2a5090" stroke-width="1.2" filter="url(#sh)"/>', ...
            bxL, bxTop, bxR-bxL, bxBot-bxTop); %#ok<AGROW>
        svg{end+1} = sprintf('<text x="%d" y="%d" font-size="12" fill="#6ea8f0" text-anchor="middle" font-weight="700">%s</text>', ...
            round((bxL+bxR)/2), round((bxTop+bxBot)/2) - 10, peripherals(p).name); %#ok<AGROW>
        for c = 1:nPins
            colKey = sprintf('%d_%s', p, char(origConns(c).peripheralPin));
            pcx = colX(periColMap(colKey));
            svg{end+1} = sprintf('<circle cx="%d" cy="%d" r="3.5" fill="#8899bb"/>', pcx, bxBot - 4); %#ok<AGROW>
            pinLabel = char(origConns(c).peripheralPin);
            periLabels(end+1) = struct('x', pcx, 'y', bxBot - 12, ...
                'text', pinLabel, 'fontSize', 9, 'fill', '#6699cc', 'fontWeight', '600'); %#ok<AGROW>
        end
    end
end

% Bridge connector for chained peripherals (vertical strip line)
for p = 2:numel(peripherals)
    if periPlacements(p).startCol <= periPlacements(p-1).endCol
        sharedCol = periPlacements(p).startCol;
        scx = colX(sharedCol);
        prevY = periPlacements(p-1).pinY;
        currY = periPlacements(p).pinY;
        svg{end+1} = sprintf('<line x1="%d" y1="%d" x2="%d" y2="%d" stroke="#66cc66" stroke-width="2" stroke-dasharray="4,3"/>', ...
            scx, min(prevY, currY), scx, max(prevY, currY)); %#ok<AGROW>
    end
end

% Same-strip links: a wire's hole and the part leg it feeds share a strip
for li = 1:numel(stripLinks)
    sl = stripLinks(li);
    if sl.y1 ~= sl.y2
        svg{end+1} = sprintf(['<line x1="%d" y1="%d" x2="%d" y2="%d" stroke="#9a9384" ' ...
            'stroke-width="1.5" stroke-dasharray="2,3"/>'], sl.x, sl.y1, sl.x, sl.y2); %#ok<AGROW>
    end
end

% Wire endpoint dots (on top of peripheral boxes, colored to match wires)
for di = 1:numel(wireEndDots)
    d = wireEndDots(di);
    svg{end+1} = sprintf('<circle cx="%d" cy="%d" r="6" fill="%s" fill-opacity="0.3" stroke="%s" stroke-width="2"/>', ...
        d.x, d.y, d.color, d.color); %#ok<AGROW>
end

% Resolve overlapping labels and emit with background rects
periLabels = resolveOverlaps(periLabels);
for li = 1:numel(periLabels)
    lbl = periLabels(li);
    estW = numel(lbl.text) * lbl.fontSize * 0.55 + 4;
    bgX = round(lbl.x - estW / 2);
    bgY = round(lbl.y - lbl.fontSize);
    bgH = lbl.fontSize + 4;
    svg{end+1} = sprintf('<rect x="%d" y="%d" width="%d" height="%d" rx="2" fill="#f0ebe0"/>', ...
        bgX, bgY, round(estW), bgH); %#ok<AGROW>
    svg{end+1} = sprintf('<text x="%d" y="%d" font-size="%d" fill="%s" text-anchor="middle" font-weight="%s">%s</text>', ...
        lbl.x, round(lbl.y), lbl.fontSize, lbl.fill, lbl.fontWeight, lbl.text); %#ok<AGROW>
end

svg{end+1} = '</svg>';
svgStr = strjoin(svg, newline);

% --- Build HTML ---
if options.title == ""
    periNames = arrayfun(@(s) string(s.name), peripherals);
    titleStr = sprintf('%s Breadboard Wiring', strjoin(periNames, ' + '));
else
    titleStr = options.title;
end

warnHtml = '';
if ~isempty(options.warnings)
    wItems = {};
    for w = 1:numel(options.warnings)
        wStr = options.warnings{w};
        if contains(wStr, {'WARNING','NOT','DAMAGE','NEVER'}, 'IgnoreCase', true)
            wCls = 'danger';
        else
            wCls = 'info';
        end
        wItems{end+1} = sprintf('<div class="warning-item %s">%s</div>', wCls, wStr); %#ok<AGROW>
    end
    warnHtml = strjoin(wItems, newline);
end
checkItems = arrayfun(@(c) sprintf('<div class="warning-item %s">%s</div>', c.severity, c.text), ...
    [checks(strcmp({checks.severity}, 'danger')), checks(strcmp({checks.severity}, 'info'))], ...
    'UniformOutput', false);
warnHtml = strjoin([checkItems(strncmp(checkItems, '<div class="warning-item danger', 31)), ...
    {warnHtml}, checkItems(~strncmp(checkItems, '<div class="warning-item danger', 31))], newline);

stepsHtml = strjoin(steps, newline);

% Machine-readable wiring spec in <head> (for tooling and regeneration)
specConns = struct('peripheral', {}, 'peripheralPin', {}, 'boardPin', {}, ...
    'role', {}, 'label', {}, 'finder', {}, 'rail', {});
for p = 1:numel(peripherals)
    for c = 1:numel(peripherals(p).connections)
        conn = peripherals(p).connections(c);
        finderText = '';
        pf = safeFieldName(resolvePinAlias(conn.boardPin, pinMap));
        if ~strcmp(conn.boardPin, '~') && isKey(pinGeo, pf)
            finderText = pinGeo(pf).finderText;
        end
        label = '';
        if isfield(conn, 'label')
            label = char(conn.label);
        end
        rail = '';
        if any(strcmp(conn.role, {'power', 'ground'})) && ~strcmp(conn.boardPin, '~')
            rail = railName(conn.role, pinDisplayName(char(resolvePinAlias(conn.boardPin, pinMap))), ...
                supplyNets);
        end
        specConns(end+1) = struct('peripheral', char(peripherals(p).name), ...
            'peripheralPin', char(conn.peripheralPin), ...
            'boardPin', resolvePinAlias(conn.boardPin, pinMap), 'role', char(conn.role), ...
            'label', label, 'finder', finderText, 'rail', rail); %#ok<AGROW>
    end
end
specJson = jsonencode(struct('board', char(boardName), ...
    'formFactor', formFactor, 'steps', stepNum, ...
    'railPairs', nRailPairs, 'supplies', {supplyNets}, ...
    'warnings', {options.warnings}, 'checks', checks, 'connections', specConns));
specJson = strrep(specJson, '</', '<\/');

html = sprintf(['<!DOCTYPE html><html><head><meta charset="UTF-8">' ...
    '<title>%s</title>' ...
    '<script type="application/json" id="wiring-spec">%s</script>' ...
    '<style>' ...
    '* { box-sizing: border-box; }' ...
    'body { background: linear-gradient(135deg, #0f0c29, #1a1a2e, #16213e);' ...
    ' color: #e0e0e0; font-family: system-ui, sans-serif;' ...
    ' margin: 0; padding: 32px 20px; display: flex; flex-direction: column; align-items: center; }' ...
    'h1 { color: #fff; font-size: 24px; font-weight: 700; margin: 0 0 6px; }' ...
    '.subtitle { color: #8892a4; font-size: 14px; margin-bottom: 14px; }' ...
    '.orient-box { margin-bottom: 16px; padding: 10px 20px; max-width: 900px;' ...
    ' border: 1.5px solid #17A2B8; border-radius: 10px;' ...
    ' background: rgba(23,162,184,0.08); color: #5dd9ed; font-weight: 600; font-size: 13px; line-height: 1.6; }' ...
    '.svg-container { background: #16213e; border-radius: 14px; padding: 24px;' ...
    ' box-shadow: 0 8px 32px rgba(0,0,0,0.5); max-width: 98vw; overflow-x: auto; }' ...
    '.steps { margin-top: 18px; max-width: 1000px; width: 100%%; display: flex; flex-direction: column; gap: 5px; }' ...
    '.step { display: flex; align-items: center; gap: 12px; padding: 8px 14px;' ...
    ' border-radius: 10px; background: rgba(255,255,255,0.03); font-size: 13px; line-height: 1.6; }' ...
    '.step-num { width: 28px; height: 28px; border-radius: 50%%;' ...
    ' display: flex; align-items: center; justify-content: center;' ...
    ' font-weight: 700; font-size: 13px; flex-shrink: 0; color: #fff; }' ...
    '.pin-finder { color: #aab4c4; font-size: 11px; display: block; margin-top: 2px; }' ...
    '.warnings { margin-top: 14px; max-width: 1000px; width: 100%%; display: flex; flex-direction: column; gap: 6px; }' ...
    '.warning-item { padding: 10px 16px; border-radius: 10px; font-size: 13px; font-weight: 500; line-height: 1.5; }' ...
    '.warning-item.danger { border: 1.5px solid #E1260C; background: rgba(225,38,12,0.08); color: #ff8a7a; }' ...
    '.warning-item.info { border: 1.5px solid #17A2B8; background: rgba(23,162,184,0.05); color: #7ad4e0; }' ...
    '.arc-note { color: #667; font-size: 12px; font-style: italic; margin-top: 8px; text-align: center; }' ...
    '</style></head><body>' ...
    '<h1>%s</h1>' ...
    '<p class="subtitle">%d connections &bull; %d rail pair%s</p>' ...
    '<div class="orient-box">%s</div>' ...
    '<div class="svg-container" style="width:min(98vw, %dpx)">%s</div>' ...
    '<div class="steps">%s</div>' ...
    '<div class="warnings">%s</div>' ...
    '</body></html>'], ...
    char(titleStr), specJson, char(titleStr), stepNum, nRailPairs, ...
    ternary(nRailPairs > 1, 's', ''), ...
    orientationText(boardName, formFactor, landmarks), svgW + 48, svgStr, stepsHtml, warnHtml);

htmlPath = fullfile(options.outputDir, ...
    sprintf('breadboard_%s_%s.html', lower(char(boardName)), ...
    char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'))));
fid = fopen(htmlPath, 'w', 'n', 'UTF-8');
fwrite(fid, html, 'char');
fclose(fid);

if options.display
    screen = get(groot, 'ScreenSize');
    figW = round(min(screen(3) * 0.9, max(800, svgW + 120)));
    figH = round(screen(4) * 0.85);
    fig = uifigure('Name', char(titleStr), 'Position', ...
        [round((screen(3) - figW) / 2), round((screen(4) - figH) / 2), figW, figH]);
    h = uihtml(fig);
    h.Position = [0 0 fig.Position(3) fig.Position(4)];
    h.HTMLSource = htmlPath;
end

% Plain-text summary of what was drawn, so the caller can relay it without
% reading the HTML, then where the diagram went
fprintf('%s\n', plainText(orientationText(boardName, formFactor, landmarks)));
for k = 1:numel(steps)
    fprintf('Step %d: %s\n', k, plainText(steps{k}));
end
for k = 1:numel(checks)
    fprintf('%s: %s\n', upper(checks(k).severity), checks(k).text);
end
fprintf('Wiring diagram saved to: %s\n', htmlPath);
if options.display
    fprintf('Opened in a MATLAB window: "%s".\n', char(titleStr));
end

if nargout == 0
    clear htmlPath;
end

end

% =========================================================================
% Helper functions
% =========================================================================

function name = railName(role, net, supplyNets)
    % Which rail a power/ground connection uses: the first supply takes the
    % bottom + rail, a second supply the top + rail; ground is bottom -.
    if strcmp(role, 'ground')
        name = 'bottom -';
    elseif numel(supplyNets) >= 2 && strcmp(net, supplyNets{2})
        name = 'top +';
    else
        name = 'bottom +';
    end
end

function s = railLabel(rail, nRailPairs)
    % Step text for a rail; "top"/"bottom" only when both rail pairs exist.
    sym = rail(end);
    if sym == '-'
        sym = char(hex2dec('2212'));
    end
    if nRailPairs == 2
        s = sprintf('%s rail %s', strtok(rail), sym);
    else
        s = sprintf('rail %s', sym);
    end
end

function svgCells = drawRail(x1, x2, cy, color, symbol)
    svgCells = {};
    svgCells{end+1} = sprintf('<rect x="%d" y="%d" width="%d" height="22" rx="3" fill="%s" fill-opacity="0.1"/>', ...
        x1, cy-11, x2-x1, color);
    svgCells{end+1} = sprintf('<line x1="%d" y1="%d" x2="%d" y2="%d" stroke="%s" stroke-width="1.2" opacity="0.5"/>', ...
        x1, cy, x2, cy, color);
    svgCells{end+1} = sprintf('<text x="%d" y="%d" font-size="14" font-weight="700" fill="%s">%s</text>', ...
        x1-16, cy+5, color, symbol);
end

function svgCells = drawWire(pathD, color, stepNum, badgeX, badgeY)
    svgCells = {};
    svgCells{end+1} = sprintf('<path d="%s" stroke="%s" stroke-width="3.5" fill="none" stroke-linecap="round" stroke-linejoin="round" opacity="0.85"/>', ...
        pathD, color);
    svgCells{end+1} = sprintf('<circle cx="%d" cy="%d" r="12" fill="%s"/>', badgeX, badgeY, color);
    svgCells{end+1} = sprintf('<text x="%d" y="%d" font-size="11" fill="#fff" text-anchor="middle" font-weight="700">%d</text>', ...
        badgeX, badgeY+4, stepNum);
end

function folder = defaultOutputDir()
    % The current folder, where the user will look for the file; tempdir
    % when the current folder is read-only.
    folder = string(pwd);
    [~, unique] = fileparts(tempname);
    probe = fullfile(folder, ".breadboard_write_test_" + string(unique));
    fid = fopen(probe, 'w');
    if fid < 0
        folder = string(tempdir);
    else
        fclose(fid);
        delete(probe);
    end
end

function s = plainText(htmlText)
    % Step/orientation HTML -> one readable line for the Command Window.
    s = regexprep(htmlText, '<div class="step-num"[^>]*>\d+</div>', '');
    s = strrep(s, '<span class="pin-finder">', ' ');
    s = regexprep(s, '<[^>]+>', '');
    s = strrep(s, '&rarr;', '->');
    s = strtrim(regexprep(s, '\s+', ' '));
end

function s = buildStep(stepNum, color, srcHtml, destHtml, finderText)
    s = sprintf(['<div class="step"><div class="step-num" style="background:%s">%d</div>' ...
        '<div><strong style="color:%s">%s wire:</strong> %s &rarr; %s' ...
        '<span class="pin-finder">%s</span></div></div>'], ...
        color, stepNum, color, roleColor(color), srcHtml, destHtml, finderText);
end

function tiers = assignTiers(xs, badgeW)
    n = numel(xs);
    tiers = ones(1, n);
    tierXs = {};
    for i = 1:n
        cx = xs(i);
        placed = false;
        for t = 1:5
            if t > numel(tierXs)
                tierXs{t} = [];
            end
            overlap = false;
            for prev = tierXs{t}
                if abs(cx - prev) < badgeW
                    overlap = true;
                    break;
                end
            end
            if ~overlap
                tiers(i) = t;
                tierXs{t}(end+1) = cx;
                placed = true;
                break;
            end
        end
        if ~placed
            tiers(i) = 1;
        end
    end
end

function resolved = resolvePinAlias(pinName, pinMap)
    pinName = char(pinName);
    if isfield(pinMap, 'pinAliases')
        fn = safeFieldName(pinName);
        if isfield(pinMap.pinAliases, fn)
            resolved = pinMap.pinAliases.(fn);
            return;
        end
    end
    resolved = pinName;
end

function fn = safeFieldName(name)
    fn = name;
    if ~isempty(fn) && (fn(1) >= '0' && fn(1) <= '9')
        fn = ['x' fn];
    end
    fn = regexprep(fn, '[^a-zA-Z0-9_]', '_');
end

function sorted = sortConnectionsByRole(conns)
    priority = zeros(1, numel(conns));
    for i = 1:numel(conns)
        switch conns(i).role
            case 'power',  priority(i) = 1;
            case 'ground', priority(i) = 2;
            otherwise,     priority(i) = 3;
        end
    end
    [~, idx] = sort(priority);
    sorted = conns(idx);
end


function s = roleColor(color)
    switch color
        case '#E1260C', s = 'Red';
        case '#7A7A7A', s = 'Black';
        case '#8C40BF', s = 'Purple';
        case '#3380D9', s = 'Blue';
        case '#D9338C', s = 'Pink';
        case '#FF8C0D', s = 'Orange';
        case '#D4A017', s = 'Yellow';
        case '#1AA673', s = 'Green';
        case '#17A2B8', s = 'Teal';
        case '#B5651D', s = 'Brown';
        otherwise,      s = 'Colored';
    end
end

function name = pinDisplayName(fieldName)
    name = fieldName;
    if ~isempty(name) && name(1) == 'x' && numel(name) > 1 && name(2) >= '0' && name(2) <= '9'
        name = name(2:end);
    end
    % Drop map-internal suffixes that disambiguate duplicate pins (GND_L1, RST_R, SCL_R)
    name = regexprep(name, '_[LRBTM]\d*$', '');
end

function labels = resolveOverlaps(labels)
    if numel(labels) < 2
        return;
    end
    CHAR_W = 5.5;
    MIN_GAP = 14;
    [~, order] = sortrows([[labels.y]', [labels.x]']);
    labels = labels(order);
    for iter = 1:5
        moved = false;
        for i = 2:numel(labels)
            for j = 1:i-1
                w1 = numel(labels(j).text) * CHAR_W * labels(j).fontSize / 9;
                w2 = numel(labels(i).text) * CHAR_W * labels(i).fontSize / 9;
                if abs(labels(i).x - labels(j).x) < (w1 + w2) / 2 && ...
                        abs(labels(i).y - labels(j).y) < MIN_GAP
                    labels(i).y = labels(j).y + MIN_GAP;
                    moved = true;
                end
            end
        end
        if ~moved
            break;
        end
    end
end

function colors = resistorBandColors(ohms)
    % 4-band code: two digits, multiplier, gold 5% tolerance. Yellow (4)
    % and gold are distinct; gold/silver multipliers cover values < 10 ohm.
    digitMap = {'#000000', '#6B3A00', '#E1260C', '#FF8C0D', '#FFD500', ...
                '#1AA673', '#3380D9', '#8C40BF', '#888888', '#FFFFFF'};
    gold = '#B8860B';
    silver = '#C0C0C0';
    if ohms <= 0
        colors = {'#000000', '#000000', '#000000', gold};
        return;
    end
    mag = floor(log10(ohms));
    first2 = round(ohms / 10^(mag - 1));
    if first2 >= 100
        first2 = 10;
        mag = mag + 1;
    end
    d1 = floor(first2 / 10);
    d2 = mod(first2, 10);
    mult = min(max(mag - 1, -2), 9);
    if mult == -2
        multColor = silver;
    elseif mult == -1
        multColor = gold;
    else
        multColor = digitMap{mult+1};
    end
    colors = {digitMap{d1+1}, digitMap{d2+1}, multColor, gold};
end

function checks = wiringSafetyChecks(peripherals, pinMap, boardInfo, parts)
    % Checks each peripheral against the board before drawing. Returns
    % severity 'danger' (can damage the board or part) or 'info' notes.
    checks = struct('severity', {}, 'text', {});
    boardV = str2double(regexp(pinMap.voltage, '[\d.]+', 'match', 'once'));
    hasVoltageField = isfield(peripherals, 'voltage');
    inputOnly = boardList(boardInfo, 'inputOnlyPins');
    avoid = boardList(boardInfo, 'avoidPins');
    outputRoles = {'pwm', 'i2c-sda', 'i2c-scl', 'spi-clk', 'spi-sdo', 'spi-cs', 'spi-dc', 'spi-rst'};
    for p = 1:numel(peripherals)
        name = char(peripherals(p).name);
        conns = peripherals(p).connections;
        pins = arrayfun(@(c) pinDisplayName(char(resolvePinAlias(c.boardPin, pinMap))), ...
            conns, 'UniformOutput', false);
        roles = arrayfun(@(c) char(c.role), conns, 'UniformOutput', false);
        isBridge = strcmp(pins, '~');
        isGnd = startsWith(pins, 'GND');
        isPwr = cellfun(@isPowerPin, pins);
        isGpio = ~isBridge & ~isGnd & ~isPwr;

        % Power and ground on the wrong kind of pin
        for c = 1:numel(conns)
            pPin = char(conns(c).peripheralPin);
            if strcmp(roles{c}, 'power') && isGnd(c)
                checks(end+1) = iCheck('danger', sprintf(['%s %s is a power connection, but it goes ' ...
                    'to %s, a ground pin. That shorts the supply; move it to a power pin.'], ...
                    name, pPin, pins{c})); %#ok<AGROW>
            elseif strcmp(roles{c}, 'ground') && isPwr(c)
                checks(end+1) = iCheck('danger', sprintf(['%s %s is a ground connection, but it goes ' ...
                    'to %s, a power pin. That shorts the supply; move it to GND.'], ...
                    name, pPin, pins{c})); %#ok<AGROW>
            elseif strcmp(roles{c}, 'power') && isGpio(c)
                checks(end+1) = iCheck('danger', sprintf(['%s %s is a power connection, but %s is ' ...
                    'not a power pin. A GPIO pin can''t power a part and can be damaged; use a ' ...
                    'power pin such as 3V3 or 5V.'], name, pPin, pins{c})); %#ok<AGROW>
            elseif strcmp(roles{c}, 'ground') && isGpio(c)
                if any(strcmpi(pins{c}, {'RST', 'RESET', 'EN', 'RUN', '3V3_EN', 'AREF'}))
                    why = sprintf(['%s is a control pin: tying it to ground holds the board in ' ...
                        'reset or switches off its supply'], pins{c});
                else
                    why = sprintf('%s is not a ground pin: if it is ever driven high it shorts to ground', pins{c});
                end
                checks(end+1) = iCheck('danger', sprintf('%s %s is a ground connection, but %s. Use a GND pin.', ...
                    name, pPin, why)); %#ok<AGROW>
            end
        end

        % Pins the board can't use this way
        for c = find(isGpio)
            pPin = char(conns(c).peripheralPin);
            if any(strcmp(pins{c}, inputOnly)) && any(strcmp(roles{c}, outputRoles))
                checks(end+1) = iCheck('info', sprintf(['%s %s won''t work on %s: that pin is ' ...
                    'input-only. Move it to an output-capable pin.'], name, pPin, pins{c})); %#ok<AGROW>
            elseif any(strcmp(pins{c}, avoid))
                checks(end+1) = iCheck('info', sprintf(['%s %s is on %s, which this board reserves ' ...
                    '(see the board notes). Pick another pin if you can.'], name, pPin, pins{c})); %#ok<AGROW>
            end
            busPins = expectedBusPins(roles{c}, pinMap);
            % Header pins labelled SDA/SCL/SCK/SDO/SDI carry the bus signal too
            namedBusPin = ~isempty(busPins) && ...
                ~isempty(regexp(pins{c}, ['^' regexprep(busLabel(roles{c}), '^\w+ ', '') '\d*$'], 'once'));
            if ~isempty(busPins) && ~any(strcmp(pins{c}, busPins)) && ~namedBusPin
                checks(end+1) = iCheck('info', sprintf(['%s %s is on %s, but this board''s hardware ' ...
                    '%s pin is %s. Use that pin unless a custom add-on uses its own pins.'], ...
                    name, pPin, pins{c}, busLabel(roles{c}), strjoin(busPins, ' or '))); %#ok<AGROW>
            end
            if strcmp(roles{c}, 'pwm') && isfield(pinMap, 'servoPins') && ...
                    ~any(strcmp(pins{c}, cellstr(pinMap.servoPins)))
                checks(end+1) = iCheck('info', sprintf(['%s %s needs a servo-capable pin, and ' ...
                    'MATLAB can''t drive a servo on %s. Use one of: %s.'], name, pPin, pins{c}, ...
                    strjoin(cellstr(pinMap.servoPins), ', '))); %#ok<AGROW>
            end
        end

        if isResistorName(name)
            if isnan(parseOhms(name))
                checks(end+1) = iCheck('info', missingResistorNote(name, pinMap.voltage)); %#ok<AGROW>
            end
            continue;
        end
        if isLedName(name)
            pinNames = arrayfun(@(c) char(c.peripheralPin), conns, 'UniformOutput', false);
            isAnode = contains(pinNames, {'anode', '+'}, 'IgnoreCase', true);
            isCathode = contains(pinNames, {'cathode', '-'}, 'IgnoreCase', true);
            if any(isAnode & isGnd) || any(isCathode & isPwr)
                checks(end+1) = iCheck('info', sprintf(['%s looks backwards: the long leg (anode, +) ' ...
                    'goes toward the pin or power, the short leg (cathode, -) toward GND. ' ...
                    'Backwards, it won''t light.'], name)); %#ok<AGROW>
            end
            if ~any(isBridge) && any(isGpio | isPwr)
                checks(end+1) = iCheck('danger', sprintf(['%s is wired with no series resistor. ' ...
                    'Without one it can burn out the LED and the board pin; add a %s resistor ' ...
                    'between the pin and the LED.'], name, ledResistorRange(pinMap.voltage))); %#ok<AGROW>
            end
            continue;
        end

        part = matchPart(name, parts);
        supply = [];
        if ~isempty(part)
            supply = part.supply(:)';
        end
        if hasVoltageField && ~isempty(peripherals(p).voltage)
            supply = parseVoltageRange(peripherals(p).voltage);
        end
        if isempty(part) && isempty(supply)
            if any(isPwr)
                checks(end+1) = iCheck('info', sprintf(['Check the supply voltage of %s before ' ...
                    'powering on. This board''s pins use %s.'], name, pinMap.voltage)); %#ok<AGROW>
            end
            continue;
        end

        note = '';
        if ~isempty(part)
            note = [' ' part.note];
        end
        pwrIdx = find(strcmp(roles, 'power') & isPwr, 1);
        supplyV = NaN;
        supplyPin = '';
        if ~isempty(pwrIdx)
            supplyPin = pins{pwrIdx};
            supplyV = pinVoltage(supplyPin, boardV, boardInfo);
        end
        gpioList = strjoin(unique(pins(isGpio), 'stable'), ', ');

        if ~isempty(supply) && ~isnan(supplyV)
            if supplyV > supply(2) + 0.25
                checks(end+1) = iCheck('danger', sprintf(['%s takes %s, but %s supplies %gV. ' ...
                    'This can damage it.%s'], name, voltRange(supply), supplyPin, supplyV, note)); %#ok<AGROW>
            elseif supplyV < supply(1) - 0.25
                checks(end+1) = iCheck('info', sprintf(['%s needs %s, but %s supplies %gV, ' ...
                    'so it may work unreliably or not at all.%s'], name, voltRange(supply), ...
                    supplyPin, supplyV, note)); %#ok<AGROW>
            end
        end

        if ~isempty(part) && part.needsDriver && any(isGpio)
            checks(end+1) = iCheck('danger', sprintf(['%s is wired straight to %s. A GPIO pin ' ...
                'can supply only about 20 mA, so this can damage the board.%s'], ...
                name, gpioList, note)); %#ok<AGROW>
        end

        if isempty(part)
            sendsSignals = any(ismember(roles, {'i2c-sda', 'i2c-scl', 'spi-sdi', 'signal'}));
            signalV = supplyV;
        else
            sendsSignals = part.sendsSignals;
            signalV = supplyV;
            if ~isempty(part.signalLevel)
                signalV = part.signalLevel;
            end
        end
        if isnan(signalV) && ~isempty(supplyPin) && ~isempty(supply)
            % Supply set by an external source (VIN, RAW): assume the part's
            % own top voltage, the worst case for the board's pins.
            signalV = supply(2);
            if ~isempty(part) && ~isempty(part.signalLevel)
                signalV = part.signalLevel;
            end
        end
        sigGpio = isGpio;
        if sendsSignals && boardV < 4 && signalV > 3.6 && ~isempty(part) && ...
                isfield(part, 'outputPins') && ~isempty(part.outputPins)
            % Only the part's output pins send signals; follow them through
            % '~' into a series resistor and a divider.
            outNames = cellstr(part.outputPins);
            pinNames = arrayfun(@(c) char(c.peripheralPin), conns, 'UniformOutput', false);
            isOut = ismember(upper(pinNames), upper(outNames));
            sigGpio = isGpio & isOut;
            for c = find(isOut & isBridge)
                checks = [checks, dividerCheck(peripherals, p, char(conns(c).peripheralPin), ...
                    signalV, pinMap)]; %#ok<AGROW>
            end
            gpioList = strjoin(unique(pins(sigGpio), 'stable'), ', ');
        end
        if sendsSignals && any(sigGpio) && boardV < 4 && signalV > 3.6
            if isnan(supplyV)
                supplyText = sprintf('%s (your external supply), so it can send up to', supplyPin);
            else
                supplyText = sprintf('%s (%gV), so it sends', supplyPin, supplyV);
            end
            checks(end+1) = iCheck('danger', sprintf(['%s is powered from %s ' ...
                '%gV signals into %s on this 3.3V board. That can damage the board: power it ' ...
                'from 3V3 if it supports 3.3V, or add a level shifter or voltage divider.%s'], ...
                name, supplyText, signalV, gpioList, note)); %#ok<AGROW>
        end
        isShifted = ~isempty(part) && ~isempty(part.signalLevel);
        if boardV > 4 && any(isGpio) && ~isempty(supply) && supply(2) < 4 && ~isShifted
            checks(end+1) = iCheck('danger', sprintf(['%s is a 3.3V part, but this board''s pins ' ...
                'use 5V signals, which can damage it on %s. Use a level shifter, or a breakout ' ...
                'with one built in.%s'], name, gpioList, note)); %#ok<AGROW>
        end
    end
end

function list = boardList(boardInfo, field)
    list = {};
    if isfield(boardInfo, field)
        list = cellstr(boardInfo.(field))';
    end
end

function pins = expectedBusPins(role, pinMap)
    % Hardware bus pins for a bus role, from every I2C*/SPI* entry in fixedPins.
    pins = {};
    sig = struct('i2c_sda', {{'I2C', 'SDA'}}, 'i2c_scl', {{'I2C', 'SCL'}}, ...
        'spi_sdo', {{'SPI', 'SDO'}}, 'spi_sdi', {{'SPI', 'SDI'}}, 'spi_clk', {{'SPI', 'SCK'}});
    key = strrep(role, '-', '_');
    if ~isfield(sig, key) || ~isfield(pinMap, 'fixedPins')
        return;
    end
    want = sig.(key);
    for b = fieldnames(pinMap.fixedPins)'
        bus = pinMap.fixedPins.(b{1});
        if startsWith(b{1}, want{1}) && isfield(bus, want{2})
            pins{end+1} = pinDisplayName(char(resolvePinAlias(bus.(want{2}), pinMap))); %#ok<AGROW>
        end
    end
end

function s = busLabel(role)
    labels = struct('i2c_sda', 'I2C SDA', 'i2c_scl', 'I2C SCL', 'spi_sdo', 'SPI SDO', ...
        'spi_sdi', 'SPI SDI', 'spi_clk', 'SPI SCK');
    s = labels.(strrep(role, '-', '_'));
end

function c = iCheck(severity, text)
    c = struct('severity', severity, 'text', text);
end

function reportUnsafeWiring(checks)
    % Danger checks also go to the Command Window, so the caller sees them.
    dangers = checks(strcmp({checks.severity}, 'danger'));
    if isempty(dangers)
        return;
    end
    state = warning('off', 'backtrace');
    restore = onCleanup(@() warning(state));
    for k = 1:numel(dangers)
        warning('generateBreadboardDiagram:unsafeWiring', '%s', dangers(k).text);
    end
end

function checks = dividerCheck(peripherals, p, outPin, signalV, pinMap)
    % A part output chained with '~' into the next part. When that part is a
    % resistor ending on a GPIO pin, look for the lower resistor from that
    % pin to GND and report the voltage the pin sees.
    checks = struct('severity', {}, 'text', {});
    name = char(peripherals(p).name);
    if p == numel(peripherals) || ~isResistorName(char(peripherals(p+1).name))
        return;    % not a resistor (e.g. a level shifter): nothing to compute
    end
    top = peripherals(p+1);
    node = pinDisplayName(char(resolvePinAlias(top.connections(end).boardPin, pinMap)));
    if strcmp(node, '~') || startsWith(node, 'GND') || isPowerPin(node)
        return;
    end
    r1 = parseOhms(char(top.name));
    r2 = NaN;
    lowerName = '';
    for q = setdiff(1:numel(peripherals), [p, p+1])
        if ~isResistorName(char(peripherals(q).name))
            continue;
        end
        qPins = arrayfun(@(c) pinDisplayName(char(resolvePinAlias(c.boardPin, pinMap))), ...
            peripherals(q).connections, 'UniformOutput', false);
        if any(strcmp(qPins, node)) && any(startsWith(qPins, 'GND'))
            r2 = parseOhms(char(peripherals(q).name));
            lowerName = char(peripherals(q).name);
            break;
        end
    end
    if isempty(lowerName)
        checks(end+1) = iCheck('danger', sprintf(['%s %s reaches %s through %s only. A series ' ...
            'resistor doesn''t lower the voltage, so %s still gets %gV. Add a resistor from %s ' ...
            'to GND to make a voltage divider (e.g. 1k in series and 2k to GND).'], ...
            name, outPin, node, char(top.name), node, signalV, node));
        return;
    end
    if isnan(r1) || isnan(r2)
        checks(end+1) = iCheck('info', sprintf(['%s %s reaches %s through a voltage divider ' ...
            '(%s, %s). Put the values in the resistor names so the voltage can be checked.'], ...
            name, outPin, node, char(top.name), lowerName));
        return;
    end
    vOut = signalV * r2 / (r1 + r2);
    if vOut > 3.6
        checks(end+1) = iCheck('danger', sprintf(['The voltage divider on %s %s (%s in series, ' ...
            '%s to GND) gives about %.1fV on %s: still too high for this 3.3V board. Make the ' ...
            'resistor to GND smaller or the series one bigger (e.g. 1k and 2k).'], ...
            name, outPin, formatOhms(r1), formatOhms(r2), vOut, node));
    else
        checks(end+1) = iCheck('info', sprintf(['%s %s reaches %s through a voltage divider ' ...
            '(%s in series, %s to GND): about %.1fV, safe for this 3.3V board.'], ...
            name, outPin, node, formatOhms(r1), formatOhms(r2), vOut));
    end
end

function part = matchPart(name, parts)
    part = [];
    for k = 1:numel(parts)
        if ~isempty(regexpi(name, parts(k).match, 'once'))
            part = parts(k);
            return;
        end
    end
end

function tf = isPowerPin(pin)
    tf = (startsWith(pin, '3V3') && ~strcmp(pin, '3V3_EN')) || startsWith(pin, '5V') || ...
        any(strcmp(pin, {'VUSB', 'VBUS', 'VSYS', 'VIN', 'RAW', 'VCC', 'IOREF'}));
end

function v = pinVoltage(pin, boardV, boardInfo)
    % Volts on a power pin; NaN when it depends on an external supply.
    if startsWith(pin, '3V3')
        v = 3.3;
    elseif startsWith(pin, '5V') || any(strcmp(pin, {'VUSB', 'VBUS'}))
        v = 5;
    elseif any(strcmp(pin, {'VCC', 'IOREF'}))
        v = boardV;
    elseif strcmp(powerSourceKind(pin, boardInfo), 'usb')
        v = 5;
    else
        v = NaN;
    end
end

function kind = powerSourceKind(pin, boardInfo)
    kind = '';
    if isfield(boardInfo, 'powerSource')
        fn = safeFieldName(pinDisplayName(char(pin)));
        if isfield(boardInfo.powerSource, fn)
            kind = boardInfo.powerSource.(fn);
        end
    end
end

function s = powerSourceNote(pin, boardInfo)
    % Where a power pin's supply comes from, for the wiring step text.
    pin = pinDisplayName(char(pin));
    switch powerSourceKind(pin, boardInfo)
        case 'usb'
            s = sprintf('%s is powered by the USB cable, so no extra supply is needed while USB is plugged in.', pin);
        case 'usb-jumper'
            s = sprintf(['%s is off unless the VUSB solder jumper on the underside is closed. ' ...
                'Otherwise power the part from an external 5V supply, with its GND joined to the board''s GND.'], pin);
        case 'external'
            s = sprintf('%s needs its own external supply; USB doesn''t power it. Check the board''s allowed range first.', pin);
        case 'adapter'
            s = sprintf('%s is powered by your USB-serial (FTDI) adapter, or by the RAW pin.', pin);
        otherwise
            s = '';
    end
end

function range = parseVoltageRange(str)
    % "3.3V" -> [2.97 3.63], "5V" -> [4.5 5.5], "3.3-5V" -> [3.3 5],
    % "3V3" -> 3.3V, "3.3V +/-10%" -> [2.97 3.63]. [] when there's no value.
    str = char(str);
    str = regexprep(str, '(\d)[Vv](\d)', '$1.$2');          % 3V3 -> 3.3
    tol = regexp(str, ['(?:' char(177) '|\+/-|\+-)\s*(\d+(?:\.\d+)?)\s*%'], 'tokens', 'once');
    str = regexprep(str, ['(?:' char(177) '|\+/-|\+-)\s*\d+(?:\.\d+)?\s*%'], '');
    str = regexprep(str, '\d+(?:\.\d+)?\s*%', '');
    nums = str2double(regexp(str, '\d+(?:\.\d+)?', 'match'));
    if isempty(nums)
        range = [];
    elseif isscalar(nums)
        pct = 10;
        if ~isempty(tol)
            pct = str2double(tol{1});
        end
        range = nums * [1 - pct/100, 1 + pct/100];
    else
        range = [min(nums) max(nums)];
    end
end

function s = voltRange(range)
    if range(1) == 0
        s = sprintf('up to %gV', range(2));
    else
        s = sprintf('%g-%gV', range(1), range(2));
    end
end

function s = ledResistorRange(voltage)
    if strcmp(voltage, '5V')
        s = ['220-330 ' char(hex2dec('03A9'))];
    else
        s = ['100-220 ' char(hex2dec('03A9'))];
    end
end

function msg = missingResistorNote(name, voltage)
    % Info note for a resistor whose name carries no value.
    msg = sprintf(['%s has no value in this diagram. Check the value printed or ' ...
        'color-coded on your part; for an LED on this %s board, %s is typical.'], ...
        name, voltage, ledResistorRange(voltage));
end

function ohms = parseOhms(name)
    % Resistance from a peripheral name: "330 Ohm", "1K", "4.7k", "10kOhm",
    % "1M", "4K7" / "4R7" (letter as decimal point). NaN if no value.
    name = char(name);
    scale = struct('R', 1, 'K', 1e3, 'M', 1e6);
    code = regexp(name, '(?<![\d.])(\d+)([RrKkM])(\d+)(?![\d.])', 'tokens', 'once');
    if ~isempty(code)
        ohms = str2double([code{1} '.' code{3}]) * scale.(upper(code{2}));
        return;
    end
    % A number with a unit wins ("220 Ohm", "10k", "1M", "330R"). A bare
    % number counts only if it isn't a label, voltage, wattage or fraction
    % ("R1", "5V", "1/4W").
    omega = char(hex2dec('03A9'));
    [toks, starts] = regexp(name, ['(\d+(?:\.\d+)?)\s*([kKM]|R(?![a-z]))?\s*(ohms?|' ...
        omega ')?'], 'tokens', 'start', 'ignorecase');
    bare = NaN;
    for k = 1:numel(toks)
        st = starts(k);
        prevCh = '';
        if st > 1
            prevCh = name(st - 1);
        end
        nextCh = '';                          % character right after the digits
        afterNum = st + numel(toks{k}{1});
        if afterNum <= numel(name)
            nextCh = name(afterNum);
        end
        value = str2double(toks{k}{1});
        unit = toks{k}{2};
        hasOhm = ~isempty(toks{k}{3});
        if ~isempty(unit) && ~strcmpi(unit, 'R')
            value = value * scale.(upper(unit));
        end
        if ~isempty(unit) || hasOhm
            ohms = value;
            return;
        end
        isLabel = ~isempty(regexp(prevCh, '[A-Za-z/]', 'once'));
        isOtherUnit = ~isempty(regexp(nextCh, '[VvWw%/A-Za-z]', 'once'));
        if isnan(bare) && ~isLabel && ~isOtherUnit
            bare = value;
        end
    end
    ohms = bare;
end

function s = formatOhms(ohms)
    % Label text, e.g. 330 -> "330Ω", 4700 -> "4.7kΩ", 1e6 -> "1MΩ".
    omega = char(hex2dec('03A9'));
    if ohms >= 1e6
        s = sprintf('%gM%s', ohms / 1e6, omega);
    elseif ohms >= 1e3
        s = sprintf('%gk%s', ohms / 1e3, omega);
    else
        s = sprintf('%g%s', ohms, omega);
    end
end

function r = ternary(cond, a, b)
    if cond
        r = a;
    else
        r = b;
    end
end

function geo = computePinGeometry(sides, isShield, L, pinLocs, rowsSel)
    % Map pin field name -> drawing position and label placement. Counting
    % and finder text come from pinLocationText.
    geo = containers.Map('KeyType', 'char', 'ValueType', 'any');
    colX = L.colX;
    ry = L.ry;
    sb = L.shieldBox;
    boardMid = round((L.boardTopY + L.boardBotY) / 2);
    for s = 1:numel(sides)
        side = sides(s);
        for k = 1:numel(side.pins)
            row = side.rows(k);
            loc = pinLocs(side.pins{k});
            g = struct('x', 0, 'y', 0, 'kind', 'header', 'side', side.name, ...
                'labelX', 0, 'labelY', 0, 'labelAnchor', 'middle', 'labelSize', 10, ...
                'rowLetter', '', 'badgeY0', NaN, 'badgeDir', 1, 'exitDir', 'up', ...
                'countText', loc.count, 'finderText', loc.finder);
            if ~isShield && s == 1
                g.kind = 'strip';
                g.x = colX(L.boardStart + row - 1);
                g.rowLetter = rowsSel.top;
                g.y = ry.(rowsSel.top);
                g.labelX = g.x;
                g.labelY = g.y + 22;
                g.badgeY0 = g.y + 46;      % inside the board, below the label
                g.badgeDir = 1;
            elseif ~isShield && s == 2
                g.kind = 'strip';
                g.x = colX(L.boardStart + row - 1);
                g.rowLetter = rowsSel.bottom;
                g.y = ry.(rowsSel.bottom);
                g.labelX = g.x;
                g.labelY = g.y - 14;
                g.badgeY0 = g.y - 36;      % inside the board, above the label
                g.badgeDir = -1;
            elseif ~isShield
                % Off-header pins (e.g. Pro Mini A4-A7): drawn inside the
                % board between columns, wired with flying jumpers.
                if mod(s, 2) == 1
                    g.x = colX(L.boardStart + row - 1) + L.CS / 2;
                else
                    g.x = colX(L.boardEnd - side.total + row) - L.CS / 2;
                end
                g.y = boardMid - 6;
                g.labelX = g.x;
                g.labelY = boardMid + 12;
                g.labelSize = 9;
                g.exitDir = 'down';
            elseif s == 2
                % Shield: second long header along the top edge (faces breadboard)
                g.x = colX(L.boardStart + row - 1);
                g.y = sb.top + 18;
                g.labelX = g.x;
                g.labelY = g.y + 20;
                g.badgeY0 = sb.top + 62;
            elseif s == 1
                % Shield: first long header along the bottom edge, offset half
                % a column so wires pass between the top-edge pins
                g.x = colX(L.boardStart + row - 1) + L.CS / 2;
                g.y = sb.bot - 18;
                g.labelX = g.x;
                g.labelY = g.y - 12;
                g.badgeY0 = sb.bot + 26;
            else
                % Shield: extra headers (e.g. ICSP) as vertical columns at the far end
                g.x = sb.vertX(s - 2);
                g.y = sb.top + 110 + (row - 1) * 20;
                g.labelY = g.y + 3;
                g.labelSize = 9;
                if mod(s, 2) == 1
                    g.labelX = g.x - 10;
                    g.labelAnchor = 'end';
                else
                    g.labelX = g.x + 10;
                    g.labelAnchor = 'start';
                end
                g.exitDir = 'right';
            end
            geo(side.pins{k}) = g;
        end
    end
end

function markHole(holeUse, col, rowLetters)
    % Record breadboard holes as taken (holeUse is a handle, so this sticks).
    key = sprintf('%d', col);
    used = '';
    if isKey(holeUse, key)
        used = holeUse(key);
    end
    holeUse(key) = unique([used, rowLetters]); %#ok<NASGU> handle object
end

function [row, y] = takeHole(holeUse, col, nearRow, allowed, ry, what)
    % Nearest free hole to nearRow in column col, within the allowed rows of
    % one 5-hole strip (ties go toward the center channel).
    key = sprintf('%d', col);
    used = '';
    if isKey(holeUse, key)
        used = holeUse(key);
    end
    free = setdiff(allowed, used);
    if isempty(free)
        error('generateBreadboardDiagram:stripFull', ...
            ['Breadboard column %d has no free hole left for %s. Too many wires share ' ...
            'one strip; split the circuit or move a part.'], col, char(what));
    end
    channelSide = 5.5;
    dist = abs(double(free) - double(nearRow)) + 0.01 * abs(double(free) - double('a') + 1 - channelSide);
    [~, k] = min(dist);
    row = free(k);
    markHole(holeUse, col, row);
    y = ry.(row);
end

function svgCells = drawDipBoard(boardName, L, landmarks)
    % Breadboard-mountable module straddling the center channel. Row 1 is at
    % the left (landmarks.rowStart), row N at the right (landmarks.rowEnd).
    svgCells = {};
    colX = L.colX;
    bx1 = colX(L.boardStart) - 13;
    bx2 = colX(L.boardEnd) + 13;
    topY = L.boardTopY;
    botY = L.boardBotY;
    midY = round((topY + botY) / 2);
    svgCells{end+1} = sprintf('<rect x="%d" y="%d" width="%d" height="%d" rx="5" fill="#1a1a1a" stroke="#555" stroke-width="1.5" filter="url(#sh)"/>', ...
        bx1, topY, bx2-bx1, botY-topY);

    nameX = round((bx1+bx2)/2);
    if contains(landmarks.rowStart, 'antenna', 'IgnoreCase', true)
        antX = colX(L.boardStart);
        svgCells{end+1} = sprintf('<rect x="%d" y="%d" width="%d" height="%d" rx="3" fill="#111" stroke="#444" stroke-width="1"/>', ...
            antX-8, topY+6, round((bx2-bx1)*0.38), botY-topY-12);
        nameX = nameX - 40;
    end
    svgCells{end+1} = sprintf('<text x="%d" y="%d" font-size="10" fill="#666" text-anchor="middle">%s</text>', ...
        nameX, midY+4, char(boardName));

    ends = {landmarks.rowStart, landmarks.rowEnd};
    usbXs = [colX(L.boardStart) - 18, colX(L.boardEnd) - 4];
    for e = 1:2
        if contains(ends{e}, 'USB', 'IgnoreCase', true)
            svgCells{end+1} = sprintf('<rect x="%d" y="%d" width="%d" height="%d" rx="2" fill="#555" stroke="#888" stroke-width="1"/>', ...
                usbXs(e), midY-14, 22, 28); %#ok<AGROW>
            svgCells{end+1} = sprintf('<text x="%d" y="%d" font-size="7" fill="#bbb" text-anchor="middle">USB</text>', ...
                usbXs(e)+11, midY+4); %#ok<AGROW>
        end
    end

    % Landmark labels
    svgCells{end+1} = sprintf('<text x="%d" y="%d" font-size="11" font-weight="700" fill="#17A2B8" text-anchor="end" transform="rotate(-90 %d %d)">%s</text>', ...
        bx1-12, midY, bx1-12, midY, landmarkTitle(landmarks.rowStart));
    svgCells{end+1} = sprintf('<text x="%d" y="%d" font-size="11" font-weight="700" fill="#17A2B8" text-anchor="end" transform="rotate(-90 %d %d)">%s</text>', ...
        bx2+22, midY, bx2+22, midY, landmarkTitle(landmarks.rowEnd));
end

function svgCells = drawShieldBoard(boardName, sb, sides, geo, landmarks)
    % Header-socket board placed below the breadboard (not plugged in).
    svgCells = {};
    midY = round((sb.top + sb.bot) / 2);
    svgCells{end+1} = sprintf('<rect x="%d" y="%d" width="%d" height="%d" rx="8" fill="#1a1a1a" stroke="#555" stroke-width="1.5" filter="url(#sh)"/>', ...
        sb.left, sb.top, sb.right - sb.left, sb.bot - sb.top);

    % Black socket strips behind each header
    for s = 1:numel(sides)
        if isempty(sides(s).pins)
            continue;
        end
        xs = cellfun(@(n) geo(n).x, sides(s).pins);
        ys = cellfun(@(n) geo(n).y, sides(s).pins);
        svgCells{end+1} = sprintf('<rect x="%d" y="%d" width="%d" height="%d" rx="2" fill="#050505" stroke="#333" stroke-width="1"/>', ...
            min(xs) - 10, min(ys) - 10, max(xs) - min(xs) + 20, max(ys) - min(ys) + 20); %#ok<AGROW>
    end

    if contains(landmarks.rowStart, 'USB', 'IgnoreCase', true)
        svgCells{end+1} = sprintf('<rect x="%d" y="%d" width="%d" height="%d" rx="3" fill="#555" stroke="#888" stroke-width="1"/>', ...
            sb.left - 16, sb.top + 110, 40, 46);
        svgCells{end+1} = sprintf('<text x="%d" y="%d" font-size="8" fill="#bbb" text-anchor="middle">USB</text>', ...
            sb.left + 4, sb.top + 136);
    end
    svgCells{end+1} = sprintf('<text x="%d" y="%d" font-size="13" fill="#666" text-anchor="middle" font-weight="700">%s</text>', ...
        round((sb.left + sb.right) / 2), midY - 6, char(boardName));
    svgCells{end+1} = sprintf('<text x="%d" y="%d" font-size="10" fill="#888" text-anchor="middle" font-style="italic">Board sits beside the breadboard &#8212; do not push it into the holes</text>', ...
        round((sb.left + sb.right) / 2), midY + 12);

    % Landmark labels
    svgCells{end+1} = sprintf('<text x="%d" y="%d" font-size="11" font-weight="700" fill="#17A2B8" text-anchor="middle" transform="rotate(-90 %d %d)">%s</text>', ...
        sb.left - 24, midY, sb.left - 24, midY, landmarkTitle(landmarks.rowStart));
    svgCells{end+1} = sprintf('<text x="%d" y="%d" font-size="11" font-weight="700" fill="#17A2B8" text-anchor="middle" transform="rotate(-90 %d %d)">%s</text>', ...
        sb.right + 8, midY, sb.right + 8, midY, landmarkTitle(landmarks.rowEnd));
end

function tf = isLedName(name)
    % A discrete LED. Whole-word match so "OLED Display" is a module; LED
    % modules, matrices and addressable strips are modules too.
    name = char(name);
    tf = ~isempty(regexpi(name, '(^|[^a-z])LED($|[^a-z])', 'once')) && ...
        isempty(regexpi(name, 'module|matrix|strip|ring|bar\s*graph|ws28|sk68|neopixel|max72', 'once'));
end

function s = landmarkTitle(label)
    s = upper(char(label));
    if ~endsWith(s, ' END')
        s = [s ' END'];
    end
end

function s = landmarkPhrase(label)
    s = char(label);
    if strcmp(s, 'far')
        s = 'far end';
    end
end

function s = orientationText(boardName, formFactor, landmarks)
    startEnd = [char(landmarks.rowStart) ' end'];
    switch formFactor
        case 'shield'
            s = sprintf(['<strong>Step 0:</strong> %s does not plug into the breadboard. ' ...
                'Place it below the breadboard with the %s on the left, and use male-to-male ' ...
                'jumper wires from its header sockets to the breadboard. ' ...
                'Count pins from the %s.'], char(boardName), startEnd, startEnd);
        case 'module'
            s = sprintf(['<strong>Step 0:</strong> %s is too wide to leave free holes on both ' ...
                'sides of one breadboard, so place it below the breadboard with the %s on the ' ...
                'left, and use female-to-male jumper wires from its header pins to the ' ...
                'breadboard. Count pins from the %s.'], char(boardName), startEnd, startEnd);
        otherwise
            s = sprintf(['<strong>Step 0:</strong> Place %s straddling the center channel, ' ...
                '%s pointing right. Count pins from the %s (left).'], ...
                char(boardName), landmarkPhrase(landmarks.rowEnd), startEnd);
    end
end

function peripherals = normalizeLegacySpiNames(peripherals)
    % Accept legacy SPI pin/role names as hidden aliases and rewrite them
    % to controller/peripheral names so only modern names are displayed.
    legacyPins = struct('MOSI', 'SDO', 'MISO', 'SDI', 'SS', 'CS');
    legacyRoles = struct('spi_mosi', 'spi-sdo', 'spi_miso', 'spi-sdi');
    for p = 1:numel(peripherals)
        for c = 1:numel(peripherals(p).connections)
            pin = char(peripherals(p).connections(c).boardPin);
            if isfield(legacyPins, pin)
                peripherals(p).connections(c).boardPin = legacyPins.(pin);
            end
            roleKey = strrep(char(peripherals(p).connections(c).role), '-', '_');
            if isfield(legacyRoles, roleKey)
                peripherals(p).connections(c).role = legacyRoles.(roleKey);
            end
        end
    end
end

function peripherals = validatePeripherals(peripherals)
    % Normalize roles and voltage fields; reject input that would draw a
    % wrong circuit (unknown roles, duplicate pin names, open bridges).
    validRoles = {'signal', 'power', 'ground', 'pwm', 'i2c-sda', 'i2c-scl', ...
        'spi-clk', 'spi-sdo', 'spi-sdi', 'spi-cs', 'spi-dc', 'spi-rst', 'bridge'};
    roleAliases = struct('gnd', 'ground', 'vcc', 'power', 'vdd', 'power', ...
        'pwr', 'power', 'sda', 'i2c-sda', 'scl', 'i2c-scl', 'servo', 'pwm');
    hasVoltage = isfield(peripherals, 'voltage');
    for p = 1:numel(peripherals)
        name = char(peripherals(p).name);
        seen = {};
        for c = 1:numel(peripherals(p).connections)
            role = lower(strtrim(char(peripherals(p).connections(c).role)));
            role = strrep(role, '_', '-');
            if isfield(roleAliases, strrep(role, '-', '_'))
                role = roleAliases.(strrep(role, '-', '_'));
            end
            if ~any(strcmp(role, validRoles))
                error('generateBreadboardDiagram:unknownRole', ...
                    'Unknown role "%s" on %s. Valid roles: %s.', ...
                    char(peripherals(p).connections(c).role), name, strjoin(validRoles, ', '));
            end
            peripherals(p).connections(c).role = role;
            peripherals(p).connections(c).boardPin = char(peripherals(p).connections(c).boardPin);
            pinName = char(peripherals(p).connections(c).peripheralPin);
            if any(strcmpi(seen, pinName))
                error('generateBreadboardDiagram:duplicatePin', ...
                    ['%s has two pins named "%s". Give each pin its own name ' ...
                    '(e.g. ''Leg 1'' and ''Leg 2'').'], name, pinName);
            end
            seen{end+1} = pinName; %#ok<AGROW>
        end
        if hasVoltage
            v = peripherals(p).voltage;
            if isnumeric(v) && ~isempty(v)
                v = sprintf('%gV', v(1));
            end
            v = char(v);
            peripherals(p).voltage = strtrim(v);
        end
    end
    checkBridges(peripherals);
end

function checkBridges(peripherals)
    % A '~' pin joins the last pin of one part to the first pin of the next
    % in the same breadboard column. Any other '~' would be left floating.
    n = numel(peripherals);
    for p = 1:n
        conns = peripherals(p).connections;
        nc = numel(conns);
        for c = 1:nc
            if ~strcmp(conns(c).boardPin, '~')
                continue;
            end
            ok = false;
            if c == nc && p < n
                ok = strcmp(peripherals(p+1).connections(1).boardPin, '~');
            end
            if ~ok && c == 1 && p > 1
                prev = peripherals(p-1).connections;
                ok = strcmp(prev(numel(prev)).boardPin, '~');
            end
            if ~ok
                error('generateBreadboardDiagram:openBridge', ...
                    ['%s pin "%s" uses ''~'' but isn''t chained to a neighbor, so it would ' ...
                    'be left unconnected. Make it the last pin of one part and list the ' ...
                    'part it joins next, with ''~'' as that part''s first pin. Where three ' ...
                    'or more parts meet (a voltage divider, a pull-up), give each of them ' ...
                    'the same board pin instead.'], ...
                    char(peripherals(p).name), char(conns(c).peripheralPin));
            end
        end
    end
end

function tf = isResistorName(name)
    % A plain resistor: "220 Ohm Resistor", "4.7k", "10kΩ". Not a
    % photoresistor, force-sensitive resistor, thermistor or potentiometer.
    name = char(name);
    if ~isempty(regexpi(name, ['photo|light.?dependent|\<ldr\>|force|\<fsr\>|' ...
            'thermistor|varistor|potentiometer|\<pot\>|trimmer'], 'once'))
        tf = false;
        return;
    end
    tf = ~isempty(regexpi(name, ['\<resistor\>|\<ohms?\>|' char(hex2dec('03A9'))], 'once'));
end

% Copyright 2026 The MathWorks, Inc.

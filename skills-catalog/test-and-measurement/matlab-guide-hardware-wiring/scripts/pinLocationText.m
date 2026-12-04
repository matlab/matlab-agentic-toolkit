function [locs, sides, rows] = pinLocationText(pinMap, boardInfo)
%pinLocationText Where each board pin is, in words a beginner can count.
%   [locs, sides, rows] = pinLocationText(pinMap, boardInfo) returns:
%     locs  - containers.Map from pin-map field name to a struct with
%             count  ("6th from USB"), finder (the full text used in wiring
%             steps, e.g. "6th from USB, row d" or "on the digital header,
%             9th from USB"), group and short (the same split into header
%             and position, for compact lists), side and row.
%     sides - header sides with their pins ordered by row ("left" and
%             "right" first).
%     rows  - breadboard row letters a dip board's two long headers sit in
%             (struct with fields top and bottom), from the registry's
%             pinRowSpan.
%   getBoardWiringInfo and generateBreadboardDiagram both use this, so the
%   board sheet and the diagram describe pins the same way.

arguments
    pinMap (1,1) struct
    boardInfo (1,1) struct
end

landmarks = struct('rowStart', 'antenna', 'rowEnd', 'USB');
if isfield(boardInfo, 'landmarks')
    landmarks = boardInfo.landmarks;
end
headerNames = struct();
if isfield(boardInfo, 'headers')
    headerNames = boardInfo.headers;
end
isShield = isfield(boardInfo, 'formFactor') && any(strcmp(boardInfo.formFactor, {'shield', 'module'}));

span = 3;
if isfield(boardInfo, 'pinRowSpan')
    span = boardInfo.pinRowSpan;
end
rows = dipRows(span);

sides = collectPinSides(pinMap);
locs = containers.Map('KeyType', 'char', 'ValueType', 'any');
for s = 1:numel(sides)
    side = sides(s);
    hdr = headerLabel(headerNames, side.name);
    for k = 1:numel(side.pins)
        row = side.rows(k);
        count = '';
        if s <= 2
            count = countingText(row, side.total, landmarks);
        end
        if startsWith(side.name, 'icsp')
            group = hdr;
            short = sprintf('pin %d', row);
            finder = sprintf('pin %d of the %s (pin 1 is marked with a dot or a 1)', row, hdr);
        elseif ~isShield && s <= 2
            group = sprintf('row %s', ternary(s == 1, rows.top, rows.bottom));
            short = count;
            finder = sprintf('%s, %s', count, group);
        elseif ~isShield
            group = hdr;
            short = ordinalStr(row);
            finder = sprintf('%s of the %s', short, hdr);
        elseif s <= 2
            group = hdr;
            short = count;
            finder = sprintf('on the %s, %s', hdr, count);
        else
            group = sprintf('%s (from the top)', hdr);
            short = ordinalStr(row);
            finder = sprintf('%s of the %s, counting from the top', short, hdr);
        end
        locs(side.pins{k}) = struct('count', count, 'finder', finder, ...
            'group', group, 'short', short, 'side', side.name, 'row', row);
    end
end

if nargout == 0
    clear locs;
end
end

function rows = dipRows(span)
    % Breadboard rows for a dip board whose two headers are span*0.1" apart.
    % Rows e and f are 0.3" apart across the channel; wider boards move the
    % headers outward, splitting the extra rows as evenly as possible so
    % both sides keep free holes for wires.
    letters = 'abcdefghij';
    extra = max(span - 3, 0);
    up = floor(extra / 2);
    down = extra - up;
    topIdx = max(5 - up, 1);
    botIdx = min(6 + down, 10);
    rows = struct('top', letters(topIdx), 'bottom', letters(botIdx));
end

function sides = collectPinSides(pinMap)
    % Group pin field names by header side, ordered by row. Sides "left" and
    % "right" come first (the two long headers); extra sides keep map order.
    pinNames = fieldnames(pinMap.pins);
    sideNames = {'left', 'right'};
    for i = 1:numel(pinNames)
        sn = pinMap.pins.(pinNames{i}).side;
        if ~any(strcmp(sideNames, sn))
            sideNames{end+1} = sn; %#ok<AGROW>
        end
    end
    sides = struct('name', sideNames, 'pins', {{}}, 'rows', [], 'total', 0);
    for s = 1:numel(sides)
        declared = 0;
        pps = pinMap.totalPinsPerSide;
        if isstruct(pps)
            fn = matlab.lang.makeValidName(sides(s).name);
            if isfield(pps, fn)
                declared = pps.(fn);
            end
        elseif s <= 2
            declared = pps;
        end
        isSide = cellfun(@(n) strcmp(pinMap.pins.(n).side, sides(s).name), pinNames);
        names = pinNames(isSide);
        sideRows = cellfun(@(n) pinMap.pins.(n).row, names);
        [sideRows, ord] = sort(sideRows);
        sides(s).pins = names(ord)';
        sides(s).rows = reshape(sideRows, 1, []);
        sides(s).total = max([declared, sides(s).rows, 0]);
    end
end

function s = countingText(row, total, landmarks)
    fromEnd = total - row + 1;
    if row <= fromEnd
        s = sprintf('%s from %s', ordinalStr(row), landmarkPhrase(landmarks.rowStart));
    else
        s = sprintf('%s from %s', ordinalStr(fromEnd), landmarkPhrase(landmarks.rowEnd));
    end
end

function name = headerLabel(headerNames, sideName)
    fn = matlab.lang.makeValidName(sideName);
    if isfield(headerNames, fn)
        name = headerNames.(fn);
    else
        name = sprintf('%s header', sideName);
    end
end

function s = ordinalStr(n)
    if n == 1,     s = '1st';
    elseif n == 2, s = '2nd';
    elseif n == 3, s = '3rd';
    else,          s = sprintf('%dth', n);
    end
end

function out = ternary(cond, a, b)
    if cond
        out = a;
    else
        out = b;
    end
end

function s = landmarkPhrase(label)
    s = char(label);
    if strcmp(s, 'far')
        s = 'far end';
    end
end

% Copyright 2026 The MathWorks, Inc.

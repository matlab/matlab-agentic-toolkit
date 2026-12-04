function [toFlash, back, reset] = boardModeSwitchText(boardName)
%boardModeSwitchText A board's own mode switches and reset button, as text.
%   [TOFLASH, BACK, RESET] = boardModeSwitchText(BOARDNAME) returns, from the
%   board setup checklist, how to set the board for flashing mode (TOFLASH,
%   for example "set J17 (SOP2) closed"), how to set it back for functional
%   mode (BACK), and the name of its reset button (RESET, for example "SW1").
%   For a board the checklist does not cover, the wording is generic. Used
%   by triageRadarSetup and diagnoseRadarCfgFile so both name the same
%   controls. No side effects.

%   Copyright 2026 The MathWorks, Inc.

arguments
    boardName (1,1) string
end

toFlash = "set the boot-mode switches for flashing mode as the " + ...
    "mmWaveRadarSetup screens show";
back = "set them back for functional mode";
reset = "the reset button";
name = upper(strtrim(erase(string(boardName), textBoundary("start") + "TI ")));
if name == ""
    return;
end
try
    rows = boardSetupChecklist();
catch
    return;
end
for k = 1:numel(rows)   % rows is a column; index it, do not loop over it
    r = rows(k);
    if ~any(upper(string(r.Boards)) == name) || isempty(r.Change)
        continue;
    end
    pos = @(p) positionWord(r.ControlType, p);
    names = arrayfun(@(c) c.Name + " (" + c.Alias + ")", r.Change);
    flashPos = arrayfun(@(c) pos(c.Flash), r.Change);
    runPos = arrayfun(@(c) pos(c.Run), r.Change);
    toFlash = "set " + strjoin(names + " " + flashPos, ", ");
    back = "set " + strjoin(names + " " + runPos, ", ");
    reset = r.ResetButton;
    return;
end
end

% ------------------------------------------------------------------------
function word = positionWord(controlType, position)
% "ON"/"OFF" as the user reads it: closed/open for a jumper.
word = position;
if controlType == "jumper"
    if position == "ON"
        word = "closed";
    else
        word = "open";
    end
end
end

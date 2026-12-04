function varargout = evaluateBoardSetupAnswers(options)
%evaluateBoardSetupAnswers Check the user's switch, reset, LED, and power answers.
%   REPORT = evaluateBoardSetupAnswers(Name,Value) compares what the user
%   reports about the board (the positions of the switches or jumpers they
%   can see, whether they reset after changing them, the power LED, and the
%   external supply) with the settings for the mode they need. It never
%   prompts: the agent asks the questions listed in
%   references/board-setup-checklist.md and passes the answers in.
%
%   REPORT = evaluateBoardSetupAnswers(Name,Value) accepts:
%     BoardName           - Board, for example "AWR6843ISK" or "TI AWR6843ISK".
%     Mode                - "Flash" (Flash Binary in hardware setup) or "Run"
%                           (functional mode, for mmWaveRadar). Default "Run".
%     Switches            - The positions the user reads, as name-value
%                           text: "S1.1=ON, S1.3=ON", "S3 OFF", "J17 closed".
%                           Names are as printed on the board; the SOP names
%                           the checklist lists for a control also work.
%                           Positions: ON/OFF, or closed/open for jumpers.
%                           Default "" (not given).
%     ResetAfterSOPChange - "Yes", "No", or "Unknown": whether the board was
%                           reset or power-cycled after the switches last
%                           changed. Default "Unknown".
%     PowerLED            - "On", "Off", or "Unknown". Default "Unknown".
%     ExternalSupply      - "Yes", "No", or "Unknown": whether a power supply
%                           is connected besides USB. Default "Unknown".
%     USBPort             - The USB connector the cable is in, as printed
%                           (for example "J5" or "FTDI_USB"). Default "".
%     Unsure              - true when the user can't tell which switch
%                           is which or is confused by the steps. Default
%                           false.
%     ReadingSource       - "Customer" (the user read the board) or
%                           "Photo" (the agent read it from the user's
%                           photo). Default "Customer".
%     ReadingConfirmed    - true once the user confirmed (or corrected)
%                           a photo reading. With ReadingSource "Photo" and
%                           no confirmation, the report holds only
%                           PhotoReadingNotConfirmed with the reading to show
%                           back; nothing is checked or advised. Default false.
%     Dependencies        - Injectable provider struct for testing.
%
%   REPORT is a struct with fields Domain, Applicable, Findings, Notes, and
%   Checklist (the board's checklist row, or empty).

%   Copyright 2026 The MathWorks, Inc.

arguments
    options.BoardName (1,1) string = ""
    options.Mode (1,1) string {mustBeMember(options.Mode, ["Flash", "Run"])} = "Run"
    options.Switches (1,1) string = ""
    options.ResetAfterSOPChange (1,1) string {mustBeMember(options.ResetAfterSOPChange, ["Yes", "No", "Unknown"])} = "Unknown"
    options.PowerLED (1,1) string {mustBeMember(options.PowerLED, ["On", "Off", "Unknown"])} = "Unknown"
    options.ExternalSupply (1,1) string {mustBeMember(options.ExternalSupply, ["Yes", "No", "Unknown"])} = "Unknown"
    options.USBPort (1,1) string = ""
    options.Unsure (1,1) logical = false
    options.ReadingSource (1,1) string {mustBeMember(options.ReadingSource, ["Customer", "Photo"])} = "Customer"
    options.ReadingConfirmed (1,1) logical = false
    options.Dependencies = []
end

% Return the report only when asked, so a bare call does not print it.
report = evaluateBoardSetupAnswersImpl(options);
if nargout > 0
    varargout{1} = report;
end
end

% ------------------------------------------------------------------------
function report = evaluateBoardSetupAnswersImpl(options)

if isempty(options.Dependencies)
    deps = struct("checklist", @boardSetupChecklist);
else
    deps = options.Dependencies;
end

report = struct( ...
    "Domain", "BoardSetup", ...
    "Applicable", true, ...
    "Findings", emptyFindings(), ...
    "Notes", string.empty(1,0), ...
    "Checklist", []);

if options.BoardName == ""
    report.Applicable = false;
    report.Notes(end+1) = "Specify which board you're using so I can verify " + ...
        "its switch settings.";
    return;
end

board = upper(strtrim(erase(options.BoardName, textBoundary("start") + "TI ")));
checklist = deps.checklist();
idx = find(arrayfun(@(r) any(upper(r.Boards) == board), checklist), 1);
if isempty(idx)
    report.Findings(end+1) = makeFinding("Informational", "BoardNotInChecklist", ...
        "This troubleshooter doesn't have verified switch settings for the " + ...
        options.BoardName + ".", ...
        "Use the switch settings shown on the 'Enable Flashing Mode' and " + ...
        "'Enable Functional Mode' screens in mmWaveRadarSetup, or check the " + ...
        "board's TI user guide.");
    report.Notes(end+1) = setupScreenNote();
    return;
end
row = checklist(idx);
report.Checklist = row;
modeName = modeLabel(options.Mode);

% A reading taken from the user's photo is checked only after the
% user confirms it: a misread switch must never lead to advice.
if options.ReadingSource == "Photo"
    if ~options.ReadingConfirmed
        report.Findings(end+1) = makeFinding("Informational", "PhotoReadingNotConfirmed", ...
            "From the photo, I read: " + photoReading(options) + ".", ...
            "Compare this reading with your board. Confirm that it's accurate, " + ...
            "or correct any misread positions (and list any switches that " + ...
            "weren't visible). I'll check the settings for " + modeName + ...
            " only after you confirm.", ...
            "Unconfirmed photo reading");
        return;
    end
    report.Notes(end+1) = "You confirmed these switch positions from your photo.";
end

% Power first: with no power, the switch settings cannot be the cause.
if options.PowerLED == "Off"
    report.Findings(end+1) = makeFinding("Confirmed", "NoPowerLED", ...
        "The board's power LED is off, which indicates the board isn't " + ...
        "receiving power.", ...
        "Verify the power connection. This board requires: " + ...
        lowerFirst(row.Power) + "." + powerLEDHint(row) + ...
        " After connecting power, reset the board.");
end
if options.ExternalSupply == "No" && row.NeedsSupply == "Yes"
    report.Findings(end+1) = makeFinding("Confirmed", "PowerSupplyNeeded", ...
        "A USB connection alone doesn't power this board.", ...
        "Connect the external power supply: " + lowerFirst(row.Power) + ...
        ". Then reset the board.");
end

% The wrong connector: power may come up, but the setup and MATLAB talk to
% another port.
if options.USBPort ~= "" && row.DataUSB ~= "" && ...
        upper(strtrim(options.USBPort)) ~= upper(row.DataUSB)
    confidence = "Likely";
    if row.WrongUSB ~= "" && upper(strtrim(options.USBPort)) == upper(row.WrongUSB)
        confidence = "Confirmed";
    end
    report.Findings(end+1) = makeFinding(confidence, "WrongUSBPort", ...
        "The USB cable is connected to " + options.USBPort + ", but hardware " + ...
        "setup and MATLAB communicate through " + row.DataUSB + " on this board.", ...
        "Move the USB cable to " + row.DataUSB + ", reset the board, and " + ...
        "check for the COM ports again. To reset, press and release the " + ...
        "reset button " + row.ResetButton + ".", "USB port: " + options.USBPort);
end

if options.Switches == ""
    report.Notes(end+1) = "To configure " + modeName + ", " + ...
        settingText(row, options.Mode) + ".";
else
    report = checkSwitches(report, row, options);
end

% The board reads the switches only when it boots or is reset (on an
% AWR2944EVM, J17 closed without a reset left it in
% functional mode). The user said there was no reset, so this is certain.
if options.ResetAfterSOPChange == "No"
    report.Findings(end+1) = makeFinding("Confirmed", "ResetNeededAfterSOPChange", ...
        "The board is still in its previous mode because it wasn't reset " + ...
        "after you changed the switches. The board reads switch settings " + ...
        "only during startup or reset.", ...
        "Reset the board after every switch change: press and release the " + ...
        "reset button " + row.ResetButton + "." + resetLEDHint(row) + ...
        " You can also power-cycle the board. Then try again.");
end

report.Notes = [report.Notes, row.Rules];
if options.Unsure && ~any(report.Notes == setupScreenNote())
    report.Notes(end+1) = setupScreenNote();
end
end

% ------------------------------------------------------------------------
function s = photoReading(options)
% The reading from a photo, in the user's words, for them to confirm.
parts = string.empty(1,0);
if options.Switches ~= ""
    parts(end+1) = "switches: " + options.Switches;
end
if options.PowerLED ~= "Unknown"
    parts(end+1) = "power LED: " + lower(options.PowerLED);
end
if options.USBPort ~= ""
    parts(end+1) = "USB cable in " + options.USBPort;
end
if options.ExternalSupply ~= "Unknown"
    parts(end+1) = "external power supply connected: " + lower(options.ExternalSupply);
end
if isempty(parts)
    s = "no settings could be read reliably";
else
    s = strjoin(parts, "; ");
end
end

% ------------------------------------------------------------------------
function s = setupScreenNote()
% When the user can't match the labels or is confused,
% the setup screens show the switch picture for their board.
s = "If you aren't sure how to identify the switches, open mmWaveRadarSetup " + ...
    "and follow the 'Enable Flashing Mode : Set the switches' or 'Enable " + ...
    "Functional Mode : Set the switches' screen, along with the reset screen. " + ...
    "These screens include a diagram of your board showing each switch position.";
end

% ------------------------------------------------------------------------
function report = checkSwitches(report, row, options)
[given, unknownNames, badValues, viaAlias] = parseSwitches(options.Switches, row);
modeName = modeLabel(options.Mode);
otherName = modeLabel(otherMode(options.Mode));

if ~isempty(badValues)
    report.Findings(end+1) = makeFinding("Likely", "SOPSettingUnrecognized", ...
        "One or more switch positions aren't valid. Use ON or OFF for " + ...
        "switches, and closed or open for jumpers.", ...
        "Recheck each position against the diagram on the corresponding " + ...
        "mmWaveRadarSetup screen. For " + modeName + ", " + ...
        settingText(row, options.Mode) + ".", join(badValues, ", "));
    report.Notes(end+1) = setupScreenNote();
end
if ~isempty(unknownNames)
    report.Notes(end+1) = "This board's checklist doesn't include " + ...
        join(unknownNames, ", ") + ". For " + modeName + ", " + ...
        settingText(row, options.Mode) + ".";
    if ~any(report.Notes == setupScreenNote())
        report.Notes(end+1) = setupScreenNote();
    end
end

% The controls that change between the two modes.
wrong = strings(1,0);
matched = strings(1,0);
for c = row.Change
    if ~isKey(given, c.Name)
        continue;
    end
    if given(c.Name) == position(c, options.Mode)
        matched(end+1) = label(row, c.Name, c.Alias, given(c.Name)); %#ok<AGROW>
    else
        wrong(end+1) = label(row, c.Name, c.Alias, given(c.Name)); %#ok<AGROW>
    end
end
if ~isempty(wrong)
    report.Findings(end+1) = makeFinding("Confirmed", "SOPWrongForMode", ...
        "The switches are currently configured for " + otherName + ...
        " instead of " + modeName + ".", ...
        "Power off the board, " + changeText(row, options.Mode) + ...
        ", and then press the reset button " + row.ResetButton + ...
        " to apply the new settings. You can also power-cycle the board. " + ...
        "Make sure 'Flash Binary' isn't running before you change switches.", ...
        join(wrong, ", "));
elseif ~isempty(matched)
    report.Findings(end+1) = makeFinding("Informational", "SOPMatchesMode", ...
        "The switch settings match " + modeName + ".", "", join(matched, ", "));
end

% The controls that stay the same in both modes.
fixedWrong = strings(1,0);
fixedSet = strings(1,0);
invertedTrap = false;
for k = row.Keep
    if isKey(given, k.Name) && given(k.Name) ~= k.Position
        fixedWrong(end+1) = label(row, k.Name, k.Alias, given(k.Name)); %#ok<AGROW>
        fixedSet(end+1) = label(row, k.Name, k.Alias, k.Position); %#ok<AGROW>
        invertedTrap = invertedTrap || (k.Alias == "SOP0" && ...
            any(viaAlias == k.Name) && any(contains(row.Rules, "inverted logic")));
    end
end
if ~isempty(fixedWrong)
    summary = "Keep these switches in the same position for both modes: " + ...
        join(fixedSet, ", ") + ".";
    if invertedTrap
        summary = summary + " On this board, S1.3 controls SOP0 using " + ...
            "inverted logic: setting S1.3 to ON pulls SOP0 low.";
    end
    report.Findings(end+1) = makeFinding("Confirmed", "FixedSwitchWrong", summary, ...
        "Power off the board, set " + join(fixedSet, ", ") + ", and then " + ...
        "press the reset button " + row.ResetButton + ". You can also " + ...
        "power-cycle the board. Make sure 'Flash Binary' isn't running " + ...
        "before you change switches.", ...
        join(fixedWrong, ", "));
    % Keep the boot-mode result, but say
    % plainly that the fixed switch is still wrong, so "match" is not read
    % as "all switches are fine".
    k = find([report.Findings.Classification] == "SOPMatchesMode", 1);
    if ~isempty(k)
        report.Findings(k).Summary = "The boot-mode switches match " + ...
            modeName + ", but a fixed switch is configured incorrectly " + ...
            "(see the next finding).";
    end
end
end

% ------------------------------------------------------------------------
function [given, unknownNames, badValues, viaAlias] = parseSwitches(text, row)
% "S1.1=ON, S1.3 OFF; J17: closed" -> map from the control's printed name to
% "ON" or "OFF". SOP aliases resolve to the printed name they belong to.
given = dictionary(string.empty, string.empty);
unknownNames = strings(1,0);
badValues = strings(1,0);
viaAlias = strings(1,0);
names = [[row.Change.Name], [row.Keep.Name]];
aliases = [[row.Change.Alias], [row.Keep.Alias]];
parts = strtrim(split(text, characterListPattern(",;")));
parts = parts(parts ~= "");
for p = parts'
    tok = regexp(p, "^([A-Za-z]+[0-9]*(?:\.[0-9]+)?)\s*[=:]?\s*(\S+)$", "tokens", "once");
    if isempty(tok)
        badValues(end+1) = p; %#ok<AGROW>
        continue;
    end
    hitName = find(upper(names) == upper(tok(1)), 1);
    hitAlias = find(upper(aliases) == upper(tok(1)) & aliases ~= "", 1);
    if ~isempty(hitName)
        printed = names(hitName);
    elseif ~isempty(hitAlias)
        printed = names(hitAlias);
        viaAlias(end+1) = printed; %#ok<AGROW>
    else
        unknownNames(end+1) = tok(1); %#ok<AGROW>
        continue;
    end
    value = normalizeValue(tok(2));
    if value == ""
        badValues(end+1) = p; %#ok<AGROW>
    else
        given(printed) = value;
    end
end
end

% ------------------------------------------------------------------------
function v = normalizeValue(word)
w = upper(word);
if ismember(w, ["ON", "CLOSED", "CLOSE", "INSTALLED", "SHORTED", "1"])
    v = "ON";
elseif ismember(w, ["OFF", "OPEN", "REMOVED", "0"])
    v = "OFF";
else
    v = "";
end
end

% ------------------------------------------------------------------------
function p = position(c, mode)
if mode == "Flash"
    p = c.Flash;
else
    p = c.Run;
end
end

% ------------------------------------------------------------------------
function s = settingText(row, mode)
% "set S1.1 (SOP2) ON, and keep S1.2 (SOP1) OFF, S1.3 (SOP0) ON".
s = changeText(row, mode);
if ~isempty(row.Keep)
    s = s + ", and keep " + join(arrayfun(@(k) label(row, k.Name, k.Alias, ...
        k.Position), row.Keep), ", ");
end
end

% ------------------------------------------------------------------------
function s = changeText(row, mode)
s = "set " + join(arrayfun(@(c) label(row, c.Name, c.Alias, position(c, mode)), ...
    row.Change), ", ");
end

% ------------------------------------------------------------------------
function s = label(row, name, alias, pos)
% "S1.1 (SOP2) ON", or "J17 (SOP2) closed" for a jumper.
s = name;
if alias ~= ""
    s = s + " (" + alias + ")";
end
if row.ControlType == "jumper"
    words = ["closed", "open"];
else
    words = ["ON", "OFF"];
end
s = s + " " + words(1 + (pos ~= "ON"));
end

% ------------------------------------------------------------------------
function m = otherMode(mode)
if mode == "Flash"
    m = "Run";
else
    m = "Flash";
end
end

% ------------------------------------------------------------------------
function s = modeLabel(mode)
if mode == "Flash"
    s = "flashing mode";
else
    s = "functional mode";
end
end

% ------------------------------------------------------------------------
function s = resetLEDHint(row)
if row.ResetLED == ""
    s = "";
else
    s = " " + row.ResetLED + ".";
end
end

% ------------------------------------------------------------------------
function s = powerLEDHint(row)
if row.PowerLED == ""
    s = "";
else
    s = " Power LED: " + row.PowerLED + ".";
end
end

% ------------------------------------------------------------------------
function s = lowerFirst(s)
% Lowercase a leading article only, so "USB" and board labels keep their case.
if startsWith(s, ["The ", "A "])
    s = lower(extractBefore(s, 2)) + extractAfter(s, 1);
end
end

% ------------------------------------------------------------------------
function f = makeFinding(confidence, classification, summary, action, evidence)
arguments
    confidence (1,1) string
    classification (1,1) string
    summary (1,1) string
    action (1,1) string
    evidence (1,1) string = ""
end
f = struct( ...
    "Confidence", confidence, ...
    "Classification", classification, ...
    "Summary", summary, ...
    "RecommendedAction", action, ...
    "OfficialFixStep", [], ...
    "Evidence", evidence);
end

% ------------------------------------------------------------------------
function f = emptyFindings()
% Same field set as every other domain's findings so the triage can
% concatenate them.
f = struct( ...
    "Confidence", {}, ...
    "Classification", {}, ...
    "Summary", {}, ...
    "RecommendedAction", {}, ...
    "OfficialFixStep", {}, ...
    "Evidence", {});
end

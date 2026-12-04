function varargout = triageRadarSetup(options)
%triageRadarSetup Symptom-first triage across every TI mmWave radar setup domain.
%   REPORT = triageRadarSetup(Symptom=TEXT) is the single entry point for a
%   user who describes a symptom ("it won't connect", "the DCA1000 times
%   out") rather than a category. It first declines a Simulink-path symptom
%   (PIL, Build and Deploy, Connected I/O, External Mode), which this skill
%   does not cover. Otherwise it runs a fast pass: the serial-port check plus
%   every domain the caller gave input for (a capture card, a .cfg file, an
%   install log or firmware-flash observation). If that pass is healthy, it
%   returns at once with a single summary note. Only when something is wrong
%   does it also run the remaining domains -- provisioning, serial port,
%   DCA1000 network, .cfg file -- and add their guidance notes, returning all
%   findings in one ranked list. No domain is skipped because an earlier one
%   already found something, and no finding is suppressed because a
%   higher-ranked one exists.
%
%   The support package installs on 64-bit Windows only, so on another
%   host the report is not applicable: its Note says so, and no area
%   check runs.
%   The hardware setup flash checks and the offline .cfg file checks still
%   run, and a Note names what was skipped. Without the serial port check,
%   HealthyConnection is false on these computers.
%
%   REPORT = triageRadarSetup(Name,Value) accepts:
%     Symptom            - User's plain-language description. Default "".
%     BoardName          - Board the user is connecting to. Passed to every
%                          domain that uses it. Default "".
%     SupportedBoards    - Live supported-board list for the user's release,
%                          passed to diagnoseSerialPortConnection. Default empty
%                          (the supported-board cross-check is skipped).
%     CaptureCard        - "Auto" (default), "Yes", or "No". Whether a DCA1000
%                          capture card is in use. "Auto" runs the DCA1000
%                          network checks only when the symptom mentions the
%                          capture card, raw data, Ethernet, UDP, or the
%                          firewall, or when RunConnectionTest is true.
%     CfgFile            - Configuration file to validate. Default "" (the .cfg
%                          check reports not applicable).
%     InstallLogFile, ObservedFlashElapsedSec, ObservedFlashLogSilenceSec,
%     Workflow
%                        - Passed to diagnoseProvisioningIssues.
%     FlashFailed        - The user reports that Flash Binary failed or
%                          hangs. Default false; a symptom that names Flash
%                          Binary or a failing firmware flash also sets it.
%                          With a capture card in use (CaptureCard), the
%                          hardware setup check also looks at whether the
%                          DCA1000 was powered during the flash.
%     DeviceChain, ObservedElapsedSec, RunOnlineChecks
%                        - Passed to diagnoseRadarCfgFile.
%     RunConnectionTest  - Passed to diagnoseDCA1000Network. Default false.
%     CompareTo          - Fingerprint of an earlier triage in this session (its
%                          REPORT.Fingerprint, or the same strings pasted back).
%                          When only the user's description of the earlier
%                          result is available, an entry can be just the area
%                          ("Provisioning", "SerialPort", "DCA1000Network", or
%                          "RadarCfgFile"), meaning "there was a problem here".
%                          Every area that had a problem then is checked again,
%                          and REPORT.Progress says what was resolved, what is
%                          still open, and what is new. Default empty (no
%                          comparison). Nothing is stored between calls.
%     Dependencies       - Injectable struct of domain runners and the host
%                          platform check for testing (default = the real
%                          domain diagnostics and ispc). See
%                          buildDefaultTriageDependencies below.
%
%   REPORT is a struct with fields:
%     Domain            - "Triage".
%     Applicable        - false when the symptom is on the Simulink path.
%     Findings          - every domain's findings, ranked by confidence
%                         (Confirmed, Likely, Informational), then the area
%                         the symptom names (for example "my .cfg file"),
%                         then setup order (provisioning, serial port,
%                         DCA1000, .cfg). Each finding also carries the
%                         Domain it came from.
%     TopFinding        - the first ranked finding (empty if none).
%     HealthyConnection - true only when the serial-port check ran, every
%                         domain that ran completed, and no Confirmed or Likely
%                         finding is outstanding. A Likely short frame period
%                         or high chirp duty is advice and does not count
%                         (it is still reported). The only gate into the
%                         example hand-off.
%     HealthyExceptCfg  - true when HealthyConnection would be true if the
%                         .cfg file's own problems were set aside: the board
%                         path is healthy, and only problems in the .cfg file
%                         itself, if any, are outstanding. Problems the .cfg
%                         check finds by asking the board (no answer,
%                         flashing mode, wrong firmware) or the capture
%                         card's status still count. Equals
%                         HealthyConnection when the .cfg file has no
%                         outstanding problem.
%     DomainReports     - struct of the individual domain reports.
%     Notes             - user-facing context, each prefixed with its
%                         domain. A healthy fast pass has one summary note.
%     DomainErrors      - raw error text from a domain that failed to run, for
%                         the agent only; never shown to the user verbatim.
%     Fingerprint       - one "Domain|Classification|Confidence" string per
%                         Confirmed or Likely finding, in ranked order. Pass it
%                         back as CompareTo after the user tries a fix.
%     Progress          - with CompareTo: struct with string arrays Resolved,
%                         StillOpen, New, and NotRechecked (fingerprint
%                         entries). Its user-facing summary is the first
%                         Note. Empty fields without CompareTo.
%
%   This function performs read-only diagnostics. It adds no checks of its own
%   beyond routing and ranking.

%   Copyright 2026 The MathWorks, Inc.

arguments
    options.Symptom (1,1) string = ""
    options.BoardName (1,1) string = ""
    options.SupportedBoards (1,:) string = string.empty(1,0)
    options.CaptureCard (1,1) string {mustBeMember(options.CaptureCard, ["Auto","Yes","No"])} = "Auto"
    options.CfgFile (1,1) string = ""
    options.InstallLogFile (1,1) string = ""
    options.ObservedFlashElapsedSec (1,1) double = NaN
    options.ObservedFlashLogSilenceSec (1,1) double = NaN
    options.Workflow (1,1) string {mustBeMember(options.Workflow, ["Standard","ProcessingChain"])} = "Standard"
    options.FlashFailed (1,1) logical = false
    options.DeviceChain (1,1) string {mustBeMember(options.DeviceChain, ["", "TDM", "DDM"])} = ""
    options.ObservedElapsedSec (1,1) double = NaN
    options.RunOnlineChecks (1,1) logical = false
    options.RunConnectionTest (1,1) logical = false
    options.CompareTo (1,:) string = string.empty(1,0)
    options.Dependencies = []
end

% Return the report only when asked, so a bare call does not print it.
report = triageRadarSetupImpl(options);
if nargout > 0
    varargout{1} = report;
end
end

% ------------------------------------------------------------------------
function report = triageRadarSetupImpl(options)

if isempty(options.Dependencies)
    deps = buildDefaultTriageDependencies();
else
    deps = options.Dependencies;
end

report = struct( ...
    "Domain", "Triage", ...
    "Applicable", true, ...
    "Findings", emptyRankedFindings(), ...
    "TopFinding", emptyRankedFindings(), ...
    "HealthyConnection", false, ...
    "HealthyExceptCfg", false, ...
    "DomainReports", struct(), ...
    "Notes", string.empty(1,0), ...
    "DomainErrors", string.empty(1,0), ...
    "Fingerprint", string.empty(1,0), ...
    "Progress", emptyProgress());

% Step 1: decline the Simulink path before any probe runs. Its "flash" and
% "won't connect" mean a compiled-model deployment or an External Mode
% target, so a Domain 1-4 probe would report a confident but wrong cause.
simulinkTerm = matchSimulinkPath(options.Symptom);
if simulinkTerm ~= ""
    report.Applicable = false;
    report.Notes(end+1) = "This describes the Simulink code generation and " + ...
        "deployment workflow (" + simulinkTerm + "), which this " + ...
        "troubleshooter does not cover. It diagnoses connecting to the radar " + ...
        "board from MATLAB, using the mmWaveRadar or dca1000 objects and " + ...
        "the mmWaveRadarSetup hardware setup. For this workflow, see the " + ...
        "Simulink section of the support package documentation, including " + ...
        "its code generation troubleshooting.";
    return;
end

% The support package installs on 64-bit Windows only (its registry lists
% PCWIN64 alone), so on another host no area check can run: say so once.
onWindows = deps.isWindows();
if ~onWindows
    report.Applicable = false;
    report.Notes(end+1) = "The Radar Toolbox Support Package for Texas " + ...
        "Instruments mmWave Radar Sensors runs on 64-bit Windows only. It " + ...
        "can't be installed on Linux or macOS. Connecting the board, the " + ...
        "DCA1000 capture card, hardware setup, and reading recordings with " + ...
        "dca1000FileReader all need a Windows computer with the support " + ...
        "package installed. Use a Windows PC; this troubleshooter's checks run there.";
    return;
end

% Step 2: fast pass -- the serial port, plus every domain the caller gave
% input for. A domain with no input can produce only guidance notes.
% An area that had a problem in the earlier triage is checked again, so a
% fix can be confirmed rather than assumed.
[previous, unreadable] = parseFingerprint(options.CompareTo);
recheck = unique(fingerprintField(previous, 1));
domains = buildDomains(options, deps, recheck);
hasInput = [domains.HasInput];
state = struct("Findings", emptyRankedFindings(), "Notes", string.empty(1,0), ...
    "AllCompleted", true, "SerialRan", false);
[report, state] = runDomains(report, state, domains(hasInput));
state = addFunctionalModeAfterFlash(state, options);
state = addWrongPortAfterFlash(state, options);
state = addConnectionLostAfterFlash(state, options);

% Step 3: a healthy fast pass exits here, without the guidance notes.
if isHealthy(state)
    report = finalizeReport(report, state, options.Symptom);
    report.Notes = "The setup checks passed. No setup problem was found. " + ...
        "To confirm the board streams data, run the streaming check: it " + ...
        "reads a few frames from the board and then releases it." + ...
        advisoryNote(report.Findings);
    report = addProgress(report, options.CompareTo, previous, unreadable);
    return;
end

% Step 4: something is wrong -- run the remaining domains too, so every
% signal and every piece of guidance is in the report.
[report, state] = runDomains(report, state, domains(~hasInput));
if ~usesCaptureCard(options, recheck)
    state.Notes(end+1) = "DCA1000: the capture card checks were skipped " + ...
        "because no DCA1000 capture card is in use. If you are using one, " + ...
        "say so and run the triage again.";
end
report = finalizeReport(report, state, options.Symptom);
report.Notes = state.Notes;
report = addProgress(report, options.CompareTo, previous, unreadable);
end

% ------------------------------------------------------------------------
function domains = buildDomains(options, deps, recheck)
% Every domain in setup order. HasInput marks the ones the fast pass runs:
% the serial port always (it decides the connection verdict), the others
% only when the caller supplied something for them to check, or when the
% earlier triage (CompareTo) found a problem there. The triage runs only on
% Windows (the support package installs nowhere else).
domains = struct("Name", {}, "Label", {}, "HasInput", {}, "Run", {});
flashFailed = options.FlashFailed || flashSymptom(options.Symptom);
captureCard = usesCaptureCard(options, recheck);
installLog = options.InstallLogFile;
runOnline = options.RunOnlineChecks;
runProvisioning = @() deps.diagnoseProvisioning( ...
    "InstallLogFile", installLog, ...
    "ObservedFlashElapsedSec", options.ObservedFlashElapsedSec, ...
    "ObservedFlashLogSilenceSec", options.ObservedFlashLogSilenceSec, ...
    "BoardName", options.BoardName, ...
    "Workflow", options.Workflow, ...
    "FlashFailed", flashFailed, ...
    "CaptureCardConnected", captureCard);
domains(end+1) = struct("Name", "Provisioning", "Label", "Hardware setup", ...
    "HasInput", installLog ~= "" || flashFailed || ...
        ~isnan(options.ObservedFlashElapsedSec) || ...
        ~isnan(options.ObservedFlashLogSilenceSec) || ...
        ismember("Provisioning", recheck), ...
    "Run", runProvisioning);
domains(end+1) = struct("Name", "SerialPort", "Label", "Serial port", ...
    "HasInput", true, ...
    "Run", @() deps.diagnoseSerial("BoardName", options.BoardName, ...
        "SupportedBoards", options.SupportedBoards));
if captureCard
    domains(end+1) = struct("Name", "DCA1000Network", "Label", "DCA1000", ...
        "HasInput", true, ...
        "Run", @() deps.diagnoseDCA1000( ...
            "BoardName", options.BoardName, ...
            "RunConnectionTest", options.RunConnectionTest));
end
% With RunOnlineChecks the .cfg diagnostic runs even with no file: it then only
% asks the board the read-only version command (liveness), so a silent board,
% for example one left in flashing mode, is not reported as connected.
domains(end+1) = struct("Name", "RadarCfgFile", "Label", "Configuration file", ...
    "HasInput", options.CfgFile ~= "" || runOnline || ...
        ismember("RadarCfgFile", recheck), ...
    "Run", @() deps.diagnoseCfg( ...
        "CfgFile", options.CfgFile, ...
        "BoardName", options.BoardName, ...
        "DeviceChain", options.DeviceChain, ...
        "ObservedElapsedSec", options.ObservedElapsedSec, ...
        "RunOnlineChecks", runOnline, ...
        "ForRawCapture", options.CaptureCard == "Yes"));
end

% ------------------------------------------------------------------------
function s = advisoryNote(findings)
% The healthy summary replaces every area note, so name the .cfg advice
% that does not block the verdict; otherwise the reset after a stop that a
% short frame period needs is easy to miss.
cls = string({findings.Classification});
likely = string({findings.Confidence}) == "Likely";
clauses = string.empty(1,0);
if any(likely & cls == "CfgShortFramePeriod")
    clauses(end+1) = "its frame period is below the recommended 33.3 ms, " + ...
        "so the board may need a reset after a stop";
end
if any(likely & cls == "CfgChirpDutyHigh")
    clauses(end+1) = "its chirps take more of each frame than TI recommends, " + ...
        "so frames can drop";
end
s = "";
if ~isempty(clauses)
    s = " The configuration file also has advice, listed with the findings (" + ...
        strjoin(clauses, "; ") + "); read it before streaming.";
end
end

% ------------------------------------------------------------------------
function [report, state] = runDomains(report, state, domains)
% A full run with the DCA1000 checks takes about 40 s, so show progress
% then; without them the run is quick and the lines only add output.
showProgress = any(string({domains.Name}) == "DCA1000Network");
for k = 1:numel(domains)
    d = domains(k);
    if showProgress
        fprintf(1, "Checking: %s\n", d.Label);
    end
    try
        r = d.Run();
    catch ME
        % One failing domain must not hide the others' findings.
        state.AllCompleted = false;
        state.Notes(end+1) = d.Label + ": this check could not complete, " + ...
            "so its result is missing from this report.";
        report.DomainErrors(end+1) = capText(d.Name + ": " + string(ME.message), ...
            MaxErrorChars());
        continue;
    end
    report.DomainReports.(d.Name) = r;
    if d.Name == "SerialPort"
        state.SerialRan = r.Applicable;
    end
    state.Notes = [state.Notes, d.Label + ": " + reshape(r.Notes, 1, [])];
    for j = 1:numel(r.Findings)
        f = r.Findings(j);
        f.Domain = d.Name;
        % Evidence can carry OS command output; keep the report size bounded.
        f.Evidence = capText(f.Evidence, MaxEvidenceChars());
        state.Findings(end+1) = f;
    end
end
end

% ------------------------------------------------------------------------
function s = capText(s, maxChars)
s = string(s);
long = strlength(s) > maxChars;
s(long) = extractBefore(s(long), maxChars + 1) + "...";
end

% ------------------------------------------------------------------------
function n = MaxEvidenceChars()
n = 500;
end

% ------------------------------------------------------------------------
function n = MaxErrorChars()
n = 300;
end

% ------------------------------------------------------------------------
function tf = isHealthy(state, ignoreCfgFile)
% Healthy-connection verdict -- the only gate into the example hand-off.
% A domain that did not complete leaves the state unknown. With
% IGNORECFGFILE, problems in the .cfg file itself are set aside
% (HealthyExceptCfg).
arguments
    state
    ignoreCfgFile (1,1) logical = false
end
conf = string({state.Findings.Confidence});
outstanding = ismember(conf, ["Confirmed", "Likely"]);
cls = string({state.Findings.Classification});
% A MATLAB session that cannot start TI's
% recording tools affects recording only; live streaming works, so it does
% not make a working setup unhealthy. It is still reported.
setAside = cls == "RecordingLaunchBlocked";
% A short frame period or a high chirp duty is advice, not a blocker, when
% Likely: the board can run the file. A Confirmed chirp duty (the board
% cannot run the frame) still counts. Both are still reported.
setAside = setAside | (ismember(cls, ["CfgShortFramePeriod", "CfgChirpDutyHigh"]) & ...
    conf == "Likely");
if ignoreCfgFile
    % The .cfg check also asks the board and the capture card; what they
    % answer (or fail to) is not a .cfg file problem. Same list as
    % BoardAnswerFindings in confirmRadarStreaming.m.
    boardAnswers = ["BoardNotResponding", "BoardInFlashingMode", ...
        "BoardVersionMismatch", "BoardIdentityMismatch", ...
        "FirmwareChainUnsupported", "CaptureBufferOverflow", "RecordingCompleted"];
    setAside = setAside | (string({state.Findings.Domain}) == "RadarCfgFile" & ...
        ~ismember(cls, boardAnswers));
end
tf = state.SerialRan && state.AllCompleted && ~any(outstanding & ~setAside);
end

% ------------------------------------------------------------------------
function report = finalizeReport(report, state, symptom)
% Rank by confidence, then the area the symptom names, then setup order.
% Never drop a finding.
report.Findings = rankFindings(state.Findings, namedDomains(symptom), ranThenStopped(symptom));
% When the board did not answer, the serial port's "cause is likely elsewhere
% (network, .cfg)" hint points away from the real cause; keep the finding but
% replace that hint.
if any(strcmp(string({report.Findings.Classification}), "BoardNotResponding"))
    for k = find(strcmp(string({report.Findings.Classification}), "Available"))
        report.Findings(k).RecommendedAction = "The port itself is fine; follow the " + ...
            "board-not-responding steps.";
    end
elseif any(strcmp(string({report.Findings.Classification}), "BoardInFlashingMode"))
    for k = find(strcmp(string({report.Findings.Classification}), "Available"))
        report.Findings(k).RecommendedAction = "The port itself is fine; the " + ...
            "board is in flashing mode, as the first finding says.";
    end
elseif any(strcmp(string({report.Findings.Classification}), "BoardInFunctionalMode"))
    for k = find(strcmp(string({report.Findings.Classification}), "Available"))
        report.Findings(k).RecommendedAction = "The port itself is fine; set the " + ...
            "board for flashing mode as the first finding says.";
    end
end
if ~isempty(report.Findings)
    report.TopFinding = report.Findings(1);
end
report.HealthyConnection = isHealthy(state);
report.HealthyExceptCfg = isHealthy(state, true);
end

% ------------------------------------------------------------------------
function term = matchSimulinkPath(symptom)
% Returns the matched Simulink-path phrase, or "" if none. Patterns are the
% Simulink deployment feature names, not bare "flash" or "connect", which
% also describe this skill's own MATLAB path.
patterns = ["\<pil\>", "processor[- ]in[- ]the[- ]loop", ...
    "build,? (and )?deploy", "connected i/?o", "external mode", ...
    "simulink model", "compiled model"];
term = "";
% char input so a non-match returns '' rather than a missing string.
text = char(lower(symptom));
for p = patterns
    m = regexp(text, p, "match", "once");
    if ~isempty(m)
        term = string(m);
        return;
    end
end
end

% ------------------------------------------------------------------------
function tf = flashSymptom(symptom)
% The symptom reports a firmware flash problem in hardware setup, including
% the firmware download (XMODEM) messages and a failed processing-chain switch.
tf = ~isempty(regexp(char(lower(symptom)), ...
    "flash binary|firmware flash|flash(ing)? (fail|hang|stuck)|stuck on flash|" + ...
    "(won't|will not|doesn't|does not|not) flash|binary transfer|" + ...
    "initiate binary|binary download|flash operation|failed to program|" + ...
    "(switch|chang)\w* (the )?processing chain\w*.{0,40}(fail|error|stuck|time)", "once"));
end

% ------------------------------------------------------------------------
function state = addFunctionalModeAfterFlash(state, options)
% On an AWR2944EVM, a firmware download started while the board
% is in functional mode times out at the handshake and sends nothing; the
% board then still answers "version". A board that answers after a failed
% flash is running its firmware, so it was not in flashing mode.
if ~(options.FlashFailed || flashSymptom(options.Symptom))
    return;
end
answered = ["BoardIdentityOK", "BoardVersionMismatch", "BoardIdentityMismatch"];
cls = string({state.Findings.Classification});
if ~any(ismember(cls, answered))
    return;
end
[toFlash, back, reset] = boardModeSwitchText(options.BoardName);
f = struct("Confidence", "Confirmed", "Classification", "BoardInFunctionalMode", ...
    "Summary", "Your board answers the version command, so it is running its " + ...
    "firmware in functional mode. A firmware flash needs the board in " + ...
    "flashing mode, which is why the flash failed; nothing was flashed.", ...
    "RecommendedAction", "Power off the board, " + toFlash + ", then power it " + ...
    "on or press " + reset + ", and run the download again. Afterwards " + back + ...
    " and press " + reset + " again for functional mode. A reset is required " + ...
    "after every switch change: until then the board stays in its old mode. " + ...
    "If it still fails, try the USB cable that came with the board. If it still fails after 2 or 3 attempts, stop and contact MathWorks Technical Support; offer the support summary and say which step failed.", ...
    "OfficialFixStep", [], "Evidence", "", "Domain", "Provisioning");
state.Findings(end+1) = f;
end

% ------------------------------------------------------------------------
function state = addWrongPortAfterFlash(state, options)
% On an AWR2944EVM, a download started on the data port times out
% at the handshake with the same message as a board in functional mode. When
% the board is confirmed in flashing mode on its control port, the port is
% what went wrong; name the control port (and the data port, if seen).
% Only the handshake timeout points to the port: a transfer that started and
% then failed (for example a reset mid-download) used the right port.
if isempty(regexp(char(lower(options.Symptom)), ...
        "initiate binary transfer|timeout waiting for the ti radar board|handshake", "once"))
    return;
end
cls = string({state.Findings.Classification});
idx = find(cls == "BoardInFlashingMode", 1);
if isempty(idx)
    return;
end
control = regexp(state.Findings(idx).Summary, "control port (COM\d+)", "tokens", "once");
if isempty(control)
    return;
end
control = string(control{1});
data = "";
for k = find(ismember(cls, ["Available", "Busy"]))
    t = regexp(state.Findings(k).Summary, "Port (COM\d+), the board's data port", "tokens", "once");
    if ~isempty(t)
        data = string(t{1});
    end
end
other = "another port";
if data ~= ""
    other = "another port, for example the data port " + data;
end
state.Findings(end+1) = struct("Confidence", "Likely", "Classification", "FlashWrongPort", ...
    "Summary", "The board is in flashing mode and waiting for a download on its " + ...
    "control port " + control + ", so the download that failed most likely used " + ...
    other + ".", ...
    "RecommendedAction", "Run the download again and choose the control port " + ...
    control + ". Only the control port takes commands and firmware downloads. " + ...
    "If it still fails, try the USB cable that came with the board. If it still fails after 2 or 3 attempts, stop and contact MathWorks Technical Support; offer the support summary and say which step failed.", ...
    "OfficialFixStep", [], "Evidence", "", "Domain", "Provisioning");
end

% ------------------------------------------------------------------------
function state = addConnectionLostAfterFlash(state, options)
% On an AWR2944EVM, pulling the USB cable or the 12 V supply
% mid-download fails it with no specific message, and the board's ports
% vanish. The previous firmware still ran after reconnecting.
if ~(options.FlashFailed || flashSymptom(options.Symptom))
    return;
end
if ~any(string({state.Findings.Classification}) == "NotDetected")
    return;
end
state.Findings(end+1) = struct("Confidence", "Likely", ...
    "Classification", "FlashConnectionLost", ...
    "Summary", "The board's ports are not visible now, so its USB or power " + ...
    "connection was probably lost during the download; that is why it failed.", ...
    "RecommendedAction", "Reconnect the board as the port finding says. An " + ...
    "interrupted download leaves the previous firmware on the board, so it is " + ...
    "not damaged: once the ports are back, check that the board's switches " + ...
    "are set for flashing mode as the setup screens show (change one only if " + ...
    "it is not), reset it, and run the download again. If it still fails, try the USB cable that came with the board. If it still fails after 2 or 3 attempts, stop and contact MathWorks Technical Support; offer the support summary and say which step failed.", ...
    "OfficialFixStep", [], "Evidence", "", "Domain", "Provisioning");
end

% ------------------------------------------------------------------------
function tf = usesCaptureCard(options, recheck)
switch options.CaptureCard
    case "Yes"
        tf = true;
    case "No"
        tf = false;
    otherwise
        % Auto: a DCA1000-only symptom, an explicit connection test, or a
        % DCA1000 problem in the earlier triage.
        tf = options.RunConnectionTest || ismember("DCA1000Network", recheck) || ...
            ~isempty(regexp(char(lower(options.Symptom)), ...
            "dca\s*1000|capture (card|board)|raw (adc|iq)|iq data|adc data|" + ...
            "firewall|udp|ethernet", "once"));
end
end

% ------------------------------------------------------------------------
function fp = makeFingerprint(findings)
% One entry per outstanding (Confirmed or Likely) finding, in ranked order.
fp = string.empty(1,0);
for k = 1:numel(findings)
    f = findings(k);
    if ismember(f.Confidence, ["Confirmed", "Likely"])
        fp(end+1) = f.Domain + "|" + f.Classification + "|" + f.Confidence; %#ok<AGROW>
    end
end
end

% ------------------------------------------------------------------------
function [entries, unreadable] = parseFingerprint(fp)
% Keeps well-formed entries for a known area; pasted text may be damaged.
fp = strtrim(fp);
fp = fp(fp ~= "");
ok = false(size(fp));
for k = 1:numel(fp)
    parts = split(fp(k), "|");
    % A full entry, or just the area when only a description was pasted.
    ok(k) = ismember(parts(1), DomainOrder()) && (isscalar(parts) || ...
        (numel(parts) == 3 && parts(2) ~= "" && ...
        ismember(parts(3), ["Confirmed", "Likely"])));
end
entries = fp(ok);
unreadable = nnz(~ok);
end

% ------------------------------------------------------------------------
function v = fingerprintField(entries, idx)
v = string.empty(1,0);
for k = 1:numel(entries)
    parts = split(entries(k), "|");
    v(end+1) = parts(idx); %#ok<AGROW>
end
end

% ------------------------------------------------------------------------
function keys = problemKeys(entries)
% Area and kind of problem; a change of confidence is still the same problem.
% An area-only entry keeps just the area.
keys = string.empty(1,0);
for k = 1:numel(entries)
    parts = split(entries(k), "|");
    keys(end+1) = strjoin(parts(1:min(2, end)), "|"); %#ok<AGROW>
end
end

% ------------------------------------------------------------------------
function [gone, matched] = matchProblems(previous, current)
% gone(i): earlier problem i is not reported now. matched(j): current problem
% j was already reported earlier. An area-only earlier entry matches any
% current problem in that area.
prevKeys = problemKeys(previous);
curKeys = problemKeys(current);
curArea = fingerprintField(current, 1);
gone = true(size(previous));
matched = false(size(current));
for i = 1:numel(previous)
    if contains(prevKeys(i), "|")
        hit = curKeys == prevKeys(i);
    else
        hit = curArea == prevKeys(i);
    end
    gone(i) = ~any(hit);
    matched = matched | hit;
end
end

% ------------------------------------------------------------------------
function report = addProgress(report, compareTo, previous, unreadable)
report.Fingerprint = makeFingerprint(report.Findings);
if isempty(compareTo)
    return;
end
current = report.Fingerprint;
% An earlier problem counts as resolved only if its area ran to completion
% and applied this time (for example, the .cfg check without the file does
% not apply); otherwise it was not checked again.
ran = string.empty(1,0);
for name = string(fieldnames(report.DomainReports))'
    r = report.DomainReports.(name);
    if ~isfield(r, "Applicable") || r.Applicable
        ran(end+1) = name; %#ok<AGROW>
    end
end
prevArea = fingerprintField(previous, 1);
[gone, matched] = matchProblems(previous, current);
report.Progress.Resolved = previous(gone & ismember(prevArea, ran));
report.Progress.NotRechecked = previous(gone & ~ismember(prevArea, ran));
report.Progress.StillOpen = current(matched);
report.Progress.New = current(~matched);

% User-facing summary first, in area words (no internal names).
p = report.Progress;
parts = string.empty(1,0);
if ~isempty(p.Resolved)
    parts(end+1) = "Resolved since the last check: " + areaList(p.Resolved) + ".";
end
if ~isempty(p.StillOpen)
    parts(end+1) = "Still open: " + areaList(p.StillOpen) + ".";
end
if ~isempty(p.New)
    parts(end+1) = "New since the last check: " + areaList(p.New) + ".";
end
if ~isempty(p.NotRechecked)
    parts(end+1) = "Not checked again this time: " + areaList(p.NotRechecked) + ".";
end
if isempty(parts)
    parts = "No problem was found in either check.";
end
if ~isempty(current)
    parts(end+1) = "Next: " + report.TopFinding.Summary;
elseif report.HealthyConnection && isempty(p.NotRechecked)
    parts(end+1) = "Nothing is outstanding now.";
end
if unreadable > 0
    parts(end+1) = "Some results from the earlier check could not be read, " + ...
        "so they are left out of this comparison.";
end
report.Notes = [strjoin(parts, " "), report.Notes];
end

% ------------------------------------------------------------------------
function s = areaList(entries)
% "serial port" or "configuration file (2 problems)", in setup order.
areas = fingerprintField(entries, 1);
labels = ["hardware setup", "serial port", "DCA1000", "configuration file"];
items = string.empty(1,0);
order = DomainOrder();
for k = 1:numel(order)
    n = nnz(areas == order(k));
    if n == 1
        items(end+1) = labels(k); %#ok<AGROW>
    elseif n > 1
        items(end+1) = labels(k) + " (" + n + " problems)"; %#ok<AGROW>
    end
end
s = strjoin(items, ", ");
end

% ------------------------------------------------------------------------
function p = emptyProgress()
p = struct("Resolved", string.empty(1,0), "StillOpen", string.empty(1,0), ...
    "New", string.empty(1,0), "NotRechecked", string.empty(1,0));
end

% ------------------------------------------------------------------------
function order = DomainOrder()
order = ["Provisioning", "SerialPort", "DCA1000Network", "RadarCfgFile"];
end

% ------------------------------------------------------------------------
function ranked = rankFindings(findings, named, ranThenStopped)
% Among findings of equal confidence, the area the user named comes
% first: "I trimmed my .cfg file and it won't stream" leads with the .cfg
% blocker even when the serial check also found something.
if isempty(findings)
    ranked = findings;
    return;
end
confidenceOrder = ["Confirmed", "Likely", "Informational"];
domainOrder = ["Provisioning", "SerialPort", "DCA1000Network", "RadarCfgFile"];
[~, c] = ismember([findings.Confidence], confidenceOrder);
[~, d] = ismember([findings.Domain], domainOrder);
c(c == 0) = numel(confidenceOrder) + 1;
d(d == 0) = numel(domainOrder) + 1;
% A session that cannot start TI's recording tools only stops a recording
% from starting. When the user says a recording ran and then stopped,
% the cause is elsewhere, so it follows the other Confirmed and Likely
% findings (still ahead of the Informational ones).
launch = ranThenStopped & [findings.Classification] == "RecordingLaunchBlocked" & c <= 2;
c = double(c);
c(launch) = 2.5;
n = double(~ismember([findings.Domain], named));
% sortrows is stable, so findings keep their domain's own order on ties.
[~, idx] = sortrows([c(:), n(:), d(:)]);
ranked = findings(idx);
end

% ------------------------------------------------------------------------
function tf = ranThenStopped(symptom)
% The user's words describe a capture or recording that ran and then
% stopped ("stops after about 10 seconds"), not one that never started.
tf = ~isempty(regexp(char(lower(symptom)), "(stops?|stopped|ends?|ended) after|after (about |around )?\d+ ?(s|sec|seconds?|minutes?)\b", "once"));
end

% ------------------------------------------------------------------------
function named = namedDomains(symptom)
% Areas the user's own words point at. Generic words ("won't connect",
% "cable") name no area, so setup order decides.
patterns = struct( ...
    "Provisioning", "install third.party|third.party software|flash binary|" + ...
        "firmware flash|flash(ing)? (fail|hang|stuck)|stuck on flash", ...
    "SerialPort", "com ?port|serial port", ...
    "DCA1000Network", "dca\s*1000|capture card|firewall|udp|ethernet", ...
    "RadarCfgFile", "\.cfg|cfg file|config(uration)? file|unrecognized command|" + ...
        "processing chain|frame period");
text = char(lower(symptom));
named = string.empty(1,0);
for f = string(fieldnames(patterns))'
    if ~isempty(regexp(text, patterns.(f), "once"))
        named(end+1) = f; %#ok<AGROW>
    end
end
end

% ------------------------------------------------------------------------
function f = emptyRankedFindings()
f = struct( ...
    "Confidence", {}, ...
    "Classification", {}, ...
    "Summary", {}, ...
    "RecommendedAction", {}, ...
    "OfficialFixStep", {}, ...
    "Evidence", {}, ...
    "Domain", {});
end

% ------------------------------------------------------------------------
function deps = buildDefaultTriageDependencies()
% Default runners call the real domain diagnostics and the real platform
% check. Unit tests pass stubs with the same fields that return canned reports.
deps.diagnoseProvisioning = @(varargin) diagnoseProvisioningIssues(varargin{:});
deps.diagnoseSerial = @(varargin) diagnoseSerialPortConnection(varargin{:});
deps.diagnoseDCA1000 = @(varargin) diagnoseDCA1000Network(varargin{:});
deps.diagnoseCfg = @(varargin) diagnoseRadarCfgFile(varargin{:});
deps.isWindows = @ispc;
end

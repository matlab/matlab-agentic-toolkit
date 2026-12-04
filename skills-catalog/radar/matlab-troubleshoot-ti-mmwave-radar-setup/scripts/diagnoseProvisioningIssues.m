function varargout = diagnoseProvisioningIssues(options)
%diagnoseProvisioningIssues Diagnose pre-connection provisioning failures.
%   REPORT = diagnoseProvisioningIssues(Name,Value) runs deterministic,
%   read-only checks on the failures that happen *before* a board or capture
%   card ever connects -- during the mmWaveRadarSetup wizard's "Install
%   Third-Party Software" and firmware "Flash Binary" steps. The support
%   package surfaces these only as a raw install log, a silently hung progress
%   bar, or one of two generic "flash failed" strings; this diagnostic turns
%   each into a named cause with the matching official recovery step.
%
%   REPORT = diagnoseProvisioningIssues(Name,Value) accepts:
%     InstallLogFile      - Path to the Hardware Setup install log (linked under
%                           "Troubleshooting Information" on the Install
%                           Third-Party Software screen). Default "". When set,
%                           the log is classified into a network / permissions /
%                           antivirus cause.
%     ObservedFlashElapsedSec - Seconds the "Flash Binary" step has been running
%                           with the progress bar still spinning. Default NaN.
%     ObservedFlashLogSilenceSec - Seconds since the flash log last advanced.
%                           Default NaN. Both are needed for the hang heuristic.
%     NormalFlashSec      - Conservative healthy-flash duration guard for this
%                           board/binary. Default 120.
%     BoardName           - Target board; AWR2944 / AWR2x44P route the flash-hang
%                           finding to the processing-chain-switch sub-check.
%                           Default "".
%     Workflow            - "Standard" or "ProcessingChain" (the AWR2944 chain
%                           update flow). Default "Standard".
%     FlashFailed         - The user reports that Flash Binary failed or
%                           hangs (including at random). Default false.
%     CaptureCardConnected - A DCA1000 capture card is connected to the radar
%                           board. With a flash problem (FlashFailed or flash
%                           timing), adds a Likely CaptureCardPoweredDuringFlash
%                           finding. Default false.
%     Dependencies        - Injectable provider struct for testing (default =
%                           real OS/file calls). See buildDefaultProvisioningDependencies.
%
%   REPORT is a struct with fields Domain, Applicable, Findings, Notes. Each
%   finding carries a Confidence tag (Confirmed/Likely/Informational) so Domain 0
%   can rank it later.
%
%   This function is observational only. It never kills a flash process, never
%   retries an install, and never writes to the board -- interrupting a flash
%   incorrectly is destructive, so it only ever recommends the documented manual
%   recovery (Ctrl+C, relaunch mmWaveRadarSetup, re-verify SOP switches + reset).

%   Copyright 2026 The MathWorks, Inc.

arguments
    options.InstallLogFile (1,1) string = ""
    options.ObservedFlashElapsedSec (1,1) double = NaN
    options.ObservedFlashLogSilenceSec (1,1) double = NaN
    options.NormalFlashSec (1,1) double {mustBePositive} = 120
    options.BoardName (1,1) string = ""
    options.Workflow (1,1) string {mustBeMember(options.Workflow, ["Standard","ProcessingChain"])} = "Standard"
    options.FlashFailed (1,1) logical = false
    options.CaptureCardConnected (1,1) logical = false
    options.Dependencies = []
end

% Return the report only when asked, so a bare call does not print it.
report = diagnoseProvisioningIssuesImpl(options);
if nargout > 0
    varargout{1} = report;
end
end

% ------------------------------------------------------------------------
function report = diagnoseProvisioningIssuesImpl(options)

if isempty(options.Dependencies)
    deps = buildDefaultProvisioningDependencies();
else
    deps = options.Dependencies;
end

report = struct( ...
    "Domain", "Provisioning", ...
    "Applicable", true, ...
    "Findings", emptyFindings(), ...
    "Notes", string.empty(1,0));

% Step 1 -- install-log classification. The HSP does not classify the cause at
% all (it shows the raw log); this names network vs. permissions vs. antivirus.
if options.InstallLogFile ~= ""
    log = deps.readInstallLog(options.InstallLogFile);
    if ~log.Ran
        report.Findings(end+1) = makeFinding("Confirmed", "InstallLogUnreadable", ...
            "The install log could not be read: " + log.ErrorText, ...
            "Confirm the path to the install log shown under 'Troubleshooting " + ...
            "Information' on the Install Third-Party Software screen, then retry.", "");
    else
        classification = classifyInstallLog(log.Text);
        report.Findings(end+1) = installFinding(classification);
    end
else
    % Guidance only: nothing says the install failed, so do not assert it.
    report.Notes(end+1) = "If the Install Third-Party Software step failed, " + ...
        "share the log linked under 'Troubleshooting Information' on that " + ...
        "hardware setup screen to find out why.";
end

% Step 2 -- flash-binary hang heuristic. A stuck flash emits no error, only a
% spinning progress bar, so elapsed time with a silent log is the only signal.
if ~isnan(options.ObservedFlashElapsedSec)
    if isnan(options.ObservedFlashLogSilenceSec)
        report.Notes(end+1) = "A flash elapsed time was given without a log-silence " + ...
            "time; both are needed to tell a hang from a slow-but-progressing flash.";
    else
        hang = evaluateFlashHang(options.ObservedFlashElapsedSec, ...
            options.ObservedFlashLogSilenceSec, NormalFlashSec=options.NormalFlashSec);
        report.Findings(end+1) = flashHangFinding(hang, options);
    end
end

% Step 2b -- a DCA1000 attached during the flash. With the capture card
% connected and powered on, flashing the radar board (seen on AWR6843ISK) can
% fail at random; hardware setup asks for the board to be disconnected from
% the DCA1000. Advice only; nothing is switched.
flashProblem = options.FlashFailed || ~isnan(options.ObservedFlashElapsedSec);
if flashProblem && options.CaptureCardConnected
    report.Findings(end+1) = makeFinding("Likely", "CaptureCardPoweredDuringFlash", ...
        "A DCA1000 capture card is connected while the radar board is being " + ...
        "flashed. With the capture card attached and powered on, flashing can fail " + ...
        "at random: disconnect the board from the DCA1000 and power off the DCA1000 " + ...
        "before Flash Binary.", ...
        "Disconnect the radar board from the DCA1000 (remove the 60-pin Samtec " + ...
        "cable) and power off the DCA1000 before Flash Binary, as hardware setup " + ...
        "asks. Then reset the radar board and run Flash Binary again in " + ...
        "mmWaveRadarSetup. Reconnect and power the DCA1000 after the flash completes. " + ...
        "If it still fails after 2 or 3 attempts, stop and contact MathWorks Technical Support; offer the support summary and say which step failed.", ...
        "Flash problem reported with a DCA1000 capture card connected");
elseif flashProblem
    flashStep = "Flash Binary";
    if options.Workflow == "ProcessingChain"
        flashStep = "the processing chain download";
    end
    report.Notes(end+1) = "If a DCA1000 capture card is attached to the board, " + ...
        "disconnect the board from it (the 60-pin Samtec cable) and power it off " + ...
        "before " + flashStep + ", as hardware setup asks.";
end

% Step 3 -- a flash that failed with a generic message. The HSP computes a
% specific reason and then discards it, so the user cannot obtain it; give
% the documented recovery instead of asking for a code.
% Without a reported flash problem this is guidance only, so it is worded
% conditionally; "check" the switches, since they may already be right.
% The firmware download screens (seen on an AWR2944EVM) can also show a
% reason (for example a timeout waiting for the board to start the transfer),
% so ask for it; the processing-chain switch downloads on its own screen.
step = "Flash Binary";
if options.Workflow == "ProcessingChain"
    step = "the processing chain download";
end
recovery = "If the setup screen showed a reason, paste it: a timeout waiting " + ...
    "for the board to start the transfer means the board was not in " + ...
    "flashing mode. Otherwise MATLAB reports only that the firmware flash " + ...
    "failed. Close and relaunch mmWaveRadarSetup, check that the board's " + ...
    "switches are set for flashing mode as the setup screens show, reset the " + ...
    "board, and run " + step + " again. If it still fails, try the USB cable that came with the board. If it still fails after 2 or 3 attempts, stop and contact MathWorks Technical Support; offer the support summary and say which step failed.";
if flashProblem
    report.Notes(end+1) = recovery;
else
    report.Notes(end+1) = "If a firmware flash failed: " + recovery;
end

end

% ------------------------------------------------------------------------
function f = installFinding(classification)
switch classification.Category
    case "Network"
        f = makeFinding("Likely", "InstallNetworkBlocked", ...
            "The third-party download appears to have been blocked by a " + ...
            "network, proxy, or certificate issue before the installer ran.", ...
            "Check your proxy/network and retry; or use 'Manually download and " + ...
            "install' on the wizard screen and follow the manual steps.", ...
            joinEvidence(classification.Evidence));
    case "Permissions"
        f = makeFinding("Likely", "InstallPermissionsBlocked", ...
            "The installer appears to have been denied administrator rights " + ...
            "(the drivers install with elevated privileges).", ...
            "Relaunch MATLAB 'as administrator' and retry 'Reinstall', or have " + ...
            "IT install the driver with the manual steps.", ...
            joinEvidence(classification.Evidence));
    case "Antivirus"
        f = makeFinding("Likely", "InstallAntivirusBlocked", ...
            "Antivirus or endpoint protection appears to have quarantined or " + ...
            "removed the downloaded installer or driver.", ...
            "Allow the download/installer in your antivirus (or have IT exempt " + ...
            "it), then retry 'Reinstall'.", ...
            joinEvidence(classification.Evidence));
    otherwise
        f = makeFinding("Informational", "InstallLogUnclassified", ...
            "The install failed but the log did not show a decisive network, " + ...
            "permissions, or antivirus cause.", ...
            "Open the raw log linked under 'Troubleshooting Information', retry " + ...
            "'Reinstall', or switch to 'Manually download and install'.", "");
end
end

% ------------------------------------------------------------------------
function f = flashHangFinding(hang, options)
isChainSwitch = options.Workflow == "ProcessingChain" || ...
    startsWith(upper(options.BoardName), "AWR2944") || ...
    startsWith(upper(options.BoardName), "AWR2E44") || ...
    startsWith(upper(options.BoardName), "XWR2944") || ...
    startsWith(upper(options.BoardName), "XWR2E44");
if ~hang.HangLikely
    f = makeFinding("Informational", "FlashProgressingNormally", ...
        "The flash step is within a normal duration or its log is still " + ...
        "advancing, so it does not look hung yet.", ...
        "Let it finish; only treat it as hung if it runs well past normal with " + ...
        "no further log activity.", "");
    return;
end
recovery = "Press Ctrl+C in the MATLAB command window to break the hang, " + ...
    "relaunch mmWaveRadarSetup, and re-verify the SOP switch positions and " + ...
    "the board reset during the 'Enable Flashing Mode' screens.";
if isChainSwitch
    f = makeFinding("Likely", "ProcessingChainSwitchStall", ...
        "The AWR2944 processing-chain update flash step has run well past a " + ...
        "normal flash with a silent log, so the chain-switch flash looks hung " + ...
        "(it shows only a spinning progress bar, no error).", recovery, "");
else
    f = makeFinding("Likely", "FlashHangLikely", ...
        "The firmware flash has run well past a normal flash with a silent " + ...
        "log, so it looks hung (it shows only a spinning progress bar, no error).", ...
        recovery, "");
end
end

% ------------------------------------------------------------------------
function s = joinEvidence(evidence)
if isempty(evidence)
    s = "";
else
    s = strjoin(evidence, " | ");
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
% Same field set as every other domain's findings so the triage
% orchestrator can concatenate them. OfficialFixStep is always empty here:
% the numbered official fix steps exist only for the serial-port pages.
f = struct( ...
    "Confidence", {}, ...
    "Classification", {}, ...
    "Summary", {}, ...
    "RecommendedAction", {}, ...
    "OfficialFixStep", {}, ...
    "Evidence", {});
end

% ------------------------------------------------------------------------
function deps = buildDefaultProvisioningDependencies()
% Default provider. Unit tests pass their own struct with the same fields to
% exercise the orchestration without files or hardware.
deps.readInstallLog = @readInstallLogReal;
end

% ------------------------------------------------------------------------
function result = readInstallLogReal(logFile)
% Read the install log the caller points at. Uses only documented file I/O --
% the log path itself comes from the wizard's "Troubleshooting Information"
% link, so this never assumes an internal path.
result = struct("Ran", true, "ErrorText", "", "Text", "");
try
    result.Text = string(fileread(logFile));
catch me
    result.Ran = false;
    result.ErrorText = string(me.message);
end
end

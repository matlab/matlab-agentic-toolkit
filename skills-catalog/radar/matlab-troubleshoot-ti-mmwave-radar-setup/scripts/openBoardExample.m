function varargout = openBoardExample(options)
%openBoardExample Open a TI mmWave example for the user, after their yes.
%   REPORT = openBoardExample(ExampleId=ID) checks, without opening anything,
%   that ID is a TI mmWave radar example name of the form "component/Name"
%   (as findBoardExamples returns it from the example's own documentation
%   page), and says what opening it does: MATLAB copies the example files
%   into WorkDir (downloading them from the MathWorks website when they are
%   not installed locally), opens the main file in the Editor, and changes
%   the current folder to WorkDir. Existing files there are not overwritten.
%
%   REPORT = openBoardExample(ExampleId=ID, Confirm=true) opens it with
%   openExample. Call it only after the user says yes.
%
%   Name-value inputs:
%     ExampleId - Example name, e.g.
%                 "timmwaveradar/GettingStartedTexasInstrumentsMmWaveRadarSensorsExample".
%                 Required. Digital-twin and Simulink deployment examples
%                 are refused (they are not live-hardware starting points).
%     WorkDir   - Folder for the copy. Default "": MATLAB's own example
%                 folder (Documents\MATLAB\Examples\<release>\<component>).
%     Confirm   - Open the example. Default false (check and describe only).
%     Dependencies - Test hook; leave unset.
%
%   REPORT has the shared fields Domain ("Examples"), Applicable, Findings,
%   Notes, plus ExampleId, WorkDir (the folder used, once opened), Opened,
%   and Files (file names copied there).
%
%   Example:
%     r = openBoardExample(ExampleId="timmwaveradar/GettingStartedTexasInstrumentsMmWaveRadarSensorsExample");
%     r = openBoardExample(ExampleId=r.ExampleId, WorkDir=fullfile(pwd, "GettingStarted"), Confirm=true);

%   Copyright 2026 The MathWorks, Inc.

arguments
    options.ExampleId (1,1) string = ""
    options.WorkDir (1,1) string = ""
    options.Confirm (1,1) logical = false
    options.Dependencies = []
end

report = openBoardExampleImpl(options);
if nargout > 0
    varargout{1} = report;
end
end

% ------------------------------------------------------------------------
function report = openBoardExampleImpl(options)
if isempty(options.Dependencies)
    deps.openExample = @openExampleReal;
    deps.listFiles = @listFilesReal;
else
    deps = options.Dependencies;
end
report = struct("Domain", "Examples", "Applicable", true, ...
    "Findings", emptyFindings(), "Notes", string.empty(1,0), ...
    "ExampleId", options.ExampleId, "WorkDir", options.WorkDir, ...
    "Opened", false, "Files", string.empty(1,0));

id = strtrim(options.ExampleId);
% Components of the verified TI mmWave examples (12 of 12 resolved and
% downloaded): the support package, Radar Toolbox, and the
% shared fusion examples.
valid = ~isempty(regexp(id, "^(timmwaveradar|radar|shared_timmwaveradar_fusion)/[A-Za-z0-9_]+$", "once"));
if ~valid
    report.Findings(end+1) = makeFinding("Informational", "ExampleNotOpened", ...
        "'" + id + "' is not a TI mmWave radar example name.", ...
        "Use the ExampleId that findBoardExamples returns for the example, " + ...
        "or open the example from its documentation page.");
    return;
end
name = extractAfter(id, "/");
if contains(lower(name), ["digitaltwin", "withpil", "pilverification", "deployingtoarm"])
    report.Findings(end+1) = makeFinding("Informational", "ExampleNotOpened", ...
        "'" + name + "' simulates the radar or deploys to the board, so it is " + ...
        "not a starting point for the connected board.", ...
        "Point the user to its documentation page instead.");
    return;
end
where = "MATLAB's example folder for this release";
if options.WorkDir ~= ""
    where = options.WorkDir;
    % Like the skill's file writers: never into the MATLAB installation.
    roots = lower(string(matlabroot));
    try
        roots(end+1) = lower(string(matlabshared.supportpkg.getSupportPackageRoot()));
    catch
        % Support package not installed: MATLAB root only.
    end
    % No support package root (for example a support package inside the
    % MATLAB folder) gives "", which would match every folder.
    roots = roots(strlength(roots) > 0);
    if isfield(deps, "protectedRoots")
        roots = lower(string(deps.protectedRoots()));
    end
    if any(startsWith(lower(absolutePath(options.WorkDir)), roots))
        report.Findings(end+1) = makeFinding("Informational", "ExampleNotOpened", ...
            "The folder " + options.WorkDir + " is inside the MATLAB " + ...
            "installation, so the example is not copied there.", ...
            "Choose a folder outside the MATLAB installation, for example " + ...
            "under the user's own work folder.");
        return;
    end
end
if ~options.Confirm
    report.Notes(end+1) = "Opening it copies the example files into " + where + ...
        " (downloading them from the MathWorks website when they are not " + ...
        "installed locally), opens " + name + " in the Editor, and changes " + ...
        "MATLAB's current folder to that folder. Existing files there are " + ...
        "not overwritten. Ask the user before opening it.";
    return;
end

% In MATLAB without a desktop the files are copied but the
% Editor step fails; report the copy so the user can open the file.
[workDir, errorText] = deps.openExample(id, options.WorkDir);
report.WorkDir = workDir;
report.Files = deps.listFiles(workDir);
mainHere = any(startsWith(report.Files, name + "."));
if errorText == "" && mainHere
    report.Opened = true;
    report.Findings(end+1) = makeFinding("Informational", "ExampleOpened", ...
        "Opened " + name + " in " + workDir + ". MATLAB's current folder is " + ...
        "now that folder.", ...
        "Adapt it to the board if the user asks (retargetRadarExample, " + ...
        "with ExampleFile set to the main file in that folder).");
elseif mainHere
    report.Findings(end+1) = makeFinding("Informational", "ExampleCopiedNotOpened", ...
        "The example files were copied to " + workDir + ", but MATLAB could " + ...
        "not open them in the Editor.", ...
        "Open " + name + " from that folder in MATLAB.", errorText);
else
    report.Findings(end+1) = makeFinding("Confirmed", "ExampleOpenFailed", ...
        "The example could not be opened.", ...
        "Check the internet connection (MATLAB downloads examples that are " + ...
        "not installed), then open it from its documentation page.", errorText);
end
end

% ------------------------------------------------------------------------
function [workDir, errorText] = openExampleReal(id, workDir)
errorText = "";
try
    if workDir == ""
        openExample(char(id));
    else
        openExample(char(id), workDir=char(workDir));
    end
catch me
    errorText = string(me.message);
end
if workDir == ""
    workDir = string(pwd);   % openExample changes to the folder it used
end
end

% ------------------------------------------------------------------------
function files = listFilesReal(folder)
files = string.empty(1,0);
if folder ~= "" && isfolder(folder)
    d = dir(folder);
    files = string({d(~[d.isdir]).name});
end
end

% ------------------------------------------------------------------------
function p = absolutePath(f)
p = string(f);
if ~startsWith(p, ["\\", "/"]) && isempty(regexp(char(p), '^[A-Za-z]:', "once"))
    p = string(fullfile(pwd, p));
end
p = strrep(p, "/", filesep);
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
f = struct("Confidence", confidence, "Classification", classification, ...
    "Summary", summary, "RecommendedAction", action, "OfficialFixStep", [], ...
    "Evidence", evidence);
end

% ------------------------------------------------------------------------
function f = emptyFindings()
f = struct("Confidence", {}, "Classification", {}, "Summary", {}, ...
    "RecommendedAction", {}, "OfficialFixStep", {}, "Evidence", {});
end

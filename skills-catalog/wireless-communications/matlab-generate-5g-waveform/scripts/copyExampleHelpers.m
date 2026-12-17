function [copied, preserved] = copyExampleHelpers(exName, scriptFile)
%COPYEXAMPLEHELPERS Copy the example helpers that a script calls into the project.
%   COPIED = copyExampleHelpers(EXNAME, SCRIPTFILE) sets up the 5G Toolbox
%   example EXNAME in a temporary folder, finds the example files that the
%   script SCRIPTFILE calls, and copies them into helpers/EXNAME next to the
%   script, so the helpers always come from the current release. COPIED is
%   a string array of the files it added or replaced. A copy that is
%   already identical is left alone. A copy that differs (an older release
%   or an edit by the user) is moved to helpers/EXNAME/previous/ first, so
%   nothing is lost, and a warning names it. PRESERVED lists those files.
%   The previous/ folder is not used by the script. The function does not
%   change the MATLAB path, and it removes the temporary folder, also on an
%   error.
%
%   The script itself puts helpers/EXNAME on the path with its first line
%   (see SKILL.md). Call this function after the script is written, and
%   again in every new task. It warns when the script calls no file of the
%   example (a wrong example name, or a script that does not call the
%   helpers yet). It also warns when a file next to the script has a
%   helper's name, because that file runs instead of the copy. A syntax
%   error in the script is reported against the script itself.
%
%   When the 5G Toolbox documentation is not installed, the example files
%   come from mathworks.com. If the Documentation Location preference is
%   Installed anyway, the function warns and uses the web for this call
%   only. If the download fails, it stops with an error that gives the
%   options: connect to the internet, or install the documentation.

arguments
    exName (1,1) string
    scriptFile (1,1) string {mustBeFile}
end

scriptFile = iFullPath(scriptFile);
targetDir = fullfile(fileparts(scriptFile), "helpers", exName);
exDir = string(tempname);
startDir = pwd;
cleanup = onCleanup(@() iRestore(startDir, exDir));
iSetupExample(exName, exDir, "copyExampleHelpers");

% Analyze a copy of the script inside the example folder, so that the
% example's files resolve from the current folder without a path change.
probe = fullfile(exDir, "copyExampleHelpersProbe.m");
copyfile(scriptFile, probe, "f");
cd(exDir);
try
    required = string(matlab.codetools.requiredFilesAndProducts(probe));
catch err
    error("copyExampleHelpers:analysis", "Cannot analyze %s: %s", scriptFile, ...
        strrep(strrep(err.message, probe, scriptFile), "copyExampleHelpersProbe", iBaseName(scriptFile)));
end
cd(startDir);

[~, names, exts] = fileparts(required);
names = unique(names + exts);
names(names == "copyExampleHelpersProbe.m") = [];
copied = strings(1, 0);
preserved = strings(1, 0);
shadowing = strings(1, 0);
nCalled = 0;
for name = names
    source = fullfile(exDir, name);
    if ~isfile(source)
        continue
    end
    nCalled = nCalled + 1;
    if isfile(fullfile(fileparts(scriptFile), name))
        shadowing(end+1) = name; %#ok<AGROW>
    end
    target = fullfile(targetDir, name);
    if isfile(target)
        if isequal(fileread(target), fileread(source))
            continue
        end
        preserved(end+1) = iKeepPrevious(target, targetDir, name); %#ok<AGROW>
    elseif ~isfolder(targetDir)
        mkdir(targetDir);
    end
    copyfile(source, target, "f");
    copied(end+1) = name; %#ok<AGROW>
end
if nCalled == 0
    warning("copyExampleHelpers:noHelpers", ...
        "%s calls no file of the example %s, so nothing was copied. " + ...
        "Check the example name, and that the script calls the helpers.", ...
        scriptFile, exName);
end
if ~isempty(shadowing)
    warning("copyExampleHelpers:shadowed", ...
        "%s holds files with a helper's name, which run instead of the copies in %s: %s. " + ...
        "Rename or remove them.", fileparts(scriptFile), targetDir, strjoin(shadowing, ", "));
end
if ~isempty(preserved)
    warning("copyExampleHelpers:keptPrevious", ...
        "Replaced helper files that differed from this release's version. " + ...
        "The previous versions are kept in %s: %s", ...
        fullfile(targetDir, "previous"), strjoin(preserved, ", "));
end
end

function kept = iKeepPrevious(target, targetDir, name)
% Move a differing copy to previous/, with a time stamp if that name is taken.
previousDir = fullfile(targetDir, "previous");
if ~isfolder(previousDir)
    mkdir(previousDir);
end
kept = name;
if isfile(fullfile(previousDir, kept))
    [~, base, ext] = fileparts(name);
    kept = base + "_" + string(datetime("now", Format="yyyyMMdd'T'HHmmss")) + ext;
end
movefile(target, fullfile(previousDir, kept));
end

function base = iBaseName(file)
[~, base] = fileparts(file);
end

function full = iFullPath(file)
info = dir(file);
full = string(fullfile(info(1).folder, info(1).name));
end

function iRestore(startDir, exDir)
if isfolder(startDir)
    cd(startDir);
end
if isfolder(exDir)
    rmdir(exDir, "s");
end
end

function iSetupExample(exName, exDir, fcn)
% Set up the example in exDir. When the Documentation Location preference
% is Installed but the documentation is not, retry once with the preference
% set to Web for this call only. When the example files cannot be found or
% downloaded, stop with the options the user has.
try
    setupExample("5g/" + exName, exDir);
catch err
    switch err.identifier
        case "MATLAB:examples:InvalidInstalledExample"
            location = settings().matlab.help.DocLocation;
            if hasTemporaryValue(location)
                previous = location.TemporaryValue;
                restore = onCleanup(@() iSetTemporary(location, previous));
            else
                restore = onCleanup(@() clearTemporaryValue(location));
            end
            location.TemporaryValue = "WEB";
            warning(fcn + ":webExampleFiles", "The Documentation Location " + ...
                "preference is Installed, but the documentation is not installed. " + ...
                "Getting the files of %s from the web for this call only.", exName);
            try
                setupExample("5g/" + exName, exDir);
            catch err2
                iNoExampleFiles(exName, fcn, err2);
            end
            clear restore
        otherwise
            iNoExampleFiles(exName, fcn, err);
    end
end
end

function iSetTemporary(location, value)
location.TemporaryValue = value;
end

function iNoExampleFiles(exName, fcn, err)
% A failed download is MATLAB:examples:UnableDownload from R2026a, and the
% websave error (MATLAB:webservices:*) before. Any other error is rethrown.
if err.identifier ~= "MATLAB:examples:UnableDownload" && ...
        ~startsWith(err.identifier, "MATLAB:webservices:")
    rethrow(err);
end
error(fcn + ":noExampleFiles", "Cannot get the files of example %s. " + ...
    "The 5G Toolbox documentation is not installed, so MATLAB downloads " + ...
    "example files from mathworks.com, and the download failed. Do one of " + ...
    "these, then run the task again:\n" + ...
    "  1. Connect to the internet.\n" + ...
    "  2. Install the documentation for this release (see the ""Install " + ...
    "Documentation"" page). If you work offline only occasionally, use the " + ...
    "installer for temporary offline use. If the computer is always offline, " + ...
    "download the documentation ISO image on a connected computer. You need " + ...
    "a MathWorks account and more than 10 GB of disk space.", exName);
end

% Copyright 2026 The MathWorks, Inc.

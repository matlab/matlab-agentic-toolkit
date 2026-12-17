function code = readExampleScript(exName)
%READEXAMPLESCRIPT Return the code of a shipped example script as text.
%   CODE = readExampleScript(EXNAME) sets up the 5G Toolbox example EXNAME
%   in a temporary folder, reads its main script and removes the folder. It
%   works without the Live Editor, so also without a desktop (matlab
%   -batch). CODE is a string scalar that you can edit with regexprep and
%   save with writelines.
%
%   From R2026a the script ships as plain-text EXNAME.m. Its %[appendix]
%   block and %[output:...] markers hold saved outputs, its %[text] lines
%   hold the prose, and its %[control:...] markers hold Live Editor control
%   positions. All of them are removed, so the code matches the .mlx route.
%
%   Before R2026a the script ships only as the live script EXNAME.mlx, an
%   Open Packaging Conventions (zip) package. Its code is in
%   matlab/document.xml, in paragraphs with the style "code". Text,
%   equations and outputs are left out.
%
%   When the 5G Toolbox documentation is not installed, the example files
%   come from mathworks.com. If the Documentation Location preference is
%   Installed anyway, the function warns and uses the web for this call
%   only. If the download fails, it stops with an error that gives the
%   options: connect to the internet, or install the documentation.

arguments
    exName (1,1) string
end

exDir = string(tempname);
cleanup = onCleanup(@() iRemoveFolder(exDir));
iSetupExample(exName, exDir, "readExampleScript");
mFile = fullfile(exDir, exName + ".m");
mlxFile = fullfile(exDir, exName + ".mlx");
if isfile(mFile)
    code = string(fileread(mFile));
    appendix = strfind(code, "%[appendix]");
    if ~isempty(appendix)
        code = extractBefore(code, appendix(1));
    end
    code = regexprep(code, "[ \t]*%\[output:[^\]\n]*\]", "");
    code = regexprep(code, "[ \t]*%\[control:[^\]\n]*\](\{[^\n]*\})?", "");
    code = regexprep(code, "^[ \t]*%\[text[^\n]*(\r?\n|$)", "", "lineanchors");
elseif isfile(mlxFile)
    code = iReadLiveScript(mlxFile);
else
    error("readExampleScript:noScript", "No %s.m or %s.mlx in %s.", exName, exName, exDir);
end
end

function code = iReadLiveScript(mlxFile)
pkgDir = tempname;
cleanup = onCleanup(@() iRemoveFolder(pkgDir));
unzip(mlxFile, pkgDir);
doc = xmlread(fullfile(pkgDir, "matlab", "document.xml"));
paragraphs = doc.getElementsByTagName("w:p");
blocks = strings(0, 1);
for k = 0:paragraphs.getLength - 1
    paragraph = paragraphs.item(k);
    style = paragraph.getElementsByTagName("w:pStyle");
    if style.getLength > 0 && string(style.item(0).getAttribute("w:val")) == "code"
        blocks(end+1, 1) = string(paragraph.getTextContent); %#ok<AGROW>
    end
end
if isempty(blocks)
    error("readExampleScript:noCode", "No code found in %s.", mlxFile);
end
code = join(blocks, newline);
end

function iRemoveFolder(folder)
if isfolder(folder)
    rmdir(folder, "s");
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

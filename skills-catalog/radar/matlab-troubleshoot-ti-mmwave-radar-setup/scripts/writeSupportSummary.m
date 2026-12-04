function varargout = writeSupportSummary(options)
%writeSupportSummary Support-ready text summary of an unresolved setup session.
%   RESULT = writeSupportSummary(Report=TRIAGE) builds a plain-text summary
%   the user can attach to a MathWorks support case when the triage
%   could not resolve the problem: MATLAB release, support package and Radar
%   Toolbox versions, board, ports, the ranked findings with their
%   recommended actions and evidence, the fixes already tried, progress since
%   the earlier check, and the connection verdict. Nothing is written unless
%   Confirm is true, and nothing is ever sent anywhere.
%
%   RESULT = writeSupportSummary(Name,Value) accepts:
%     Report        - Report returned by triageRadarSetup. Default struct()
%                     (an empty summary with a Note).
%     BoardName     - Board the user is using. Default "".
%     Ports         - COM ports to list. Default empty: the ports named in
%                     the findings are listed.
%     FixesTried    - What the user already tried, one entry per fix, in
%                     their words. Default empty.
%     Redact        - Replace the computer name, user name, and user folder
%                     paths with placeholders. Default true.
%     Confirm       - Write the summary to a file. Default false (the text
%                     and the proposed file name only).
%     OutputFolder  - Folder for the file. Required when Confirm is true;
%                     must not be inside the MATLAB or support package
%                     installation.
%     Dependencies  - Injectable struct for testing (default = the real
%                     environment and file system). See
%                     buildDefaultSummaryDependencies below.
%
%   RESULT is a struct with fields:
%     Domain        - "SupportSummary".
%     Applicable    - false when no triage report was given.
%     Text          - the summary text (redacted unless Redact is false).
%     ProposedFile  - where the file would be (or was) written; "" when no
%                     OutputFolder was given.
%     WrittenFile   - the file written, or "" when nothing was written.
%     Notes         - user-facing notes.
%
%   The summary names no internal identifiers: message IDs and the raw error
%   text of a check that could not run are left out.

%   Copyright 2026 The MathWorks, Inc.

arguments
    options.Report (1,1) struct = struct()
    options.BoardName (1,1) string = ""
    options.Ports (1,:) string = string.empty(1,0)
    options.FixesTried (1,:) string = string.empty(1,0)
    options.Redact (1,1) logical = true
    options.Confirm (1,1) logical = false
    options.OutputFolder (1,1) string = ""
    options.Dependencies = []
end

% Return the result only when asked, so a bare call does not print it.
result = writeSupportSummaryImpl(options);
if nargout > 0
    varargout{1} = result;
end
end

% ------------------------------------------------------------------------
function result = writeSupportSummaryImpl(options)

if isempty(options.Dependencies)
    deps = buildDefaultSummaryDependencies();
else
    deps = options.Dependencies;
end

result = struct( ...
    "Domain", "SupportSummary", ...
    "Applicable", true, ...
    "Text", "", ...
    "ProposedFile", "", ...
    "WrittenFile", "", ...
    "Notes", string.empty(1,0));

report = options.Report;
if ~isfield(report, "Findings")
    result.Applicable = false;
    result.Notes(end+1) = "Run the setup checks first; the summary is built " + ...
        "from their results.";
    return;
end

env = deps.environment();
text = buildText(report, options, env, deps.now());
text = removeInternalIds(text);
if options.Redact
    text = redact(text, env);
end
result.Text = text;

if options.OutputFolder == ""
    result.Notes(end+1) = "Nothing was written. Say where to save the " + ...
        "summary if you want a file to attach to a support case.";
    return;
end
folder = options.OutputFolder;
if any(startsWith(lower(fullPath(folder)), lower(deps.protectedRoots())))
    result.Notes(end+1) = "Nothing was written. The summary cannot be saved " + ...
        "inside the MATLAB or support package installation; choose another " + ...
        "folder.";
    return;
end

stem = "ti-radar-support-summary-" + string(deps.now(), "yyyyMMdd");
[path, existingSame] = nextFreeName(deps, folder, stem, text);
result.ProposedFile = path;
if ~options.Confirm
    result.Notes(end+1) = "Nothing was written. Confirm to save the summary " + ...
        "as " + path + ".";
    return;
end
if existingSame
    result.WrittenFile = path;
    result.Notes(end+1) = "This summary already exists with the same " + ...
        "content; it was not written again.";
    return;
end
deps.writeText(path, text);
result.WrittenFile = path;
result.Notes(end+1) = "The summary was saved. Attach it to your support " + ...
    "case; it was not sent anywhere.";
end

% ------------------------------------------------------------------------
function text = buildText(report, options, env, when)
nl = newline;
lines = [ ...
    "TI mmWave radar setup: support summary"
    "Created: " + string(when, "yyyy-MM-dd HH:mm")
    ""
    "MATLAB: " + env.MatlabVersion + " (" + env.Release + ")"
    "Radar Toolbox: " + env.RadarToolboxVersion
    "TI mmWave Radar support package: " + env.SupportPackageVersion
    "Operating system: " + env.OS
    "Board: " + orNotGiven(options.BoardName)
    "Ports: " + orNotGiven(strjoin(portsFor(report, options.Ports), ", "))
    ""];

healthy = isfield(report, "HealthyConnection") && report.HealthyConnection;
if healthy
    verdict = "The setup checks passed.";
else
    verdict = "The setup checks did not pass.";
end
lines = [lines; "Result: " + verdict; ""];

lines(end+1) = "Findings, most important first:";
findings = report.Findings;
if isempty(findings)
    lines(end+1) = "  (none)";
end
for k = 1:numel(findings)
    f = findings(k);
    area = "";
    if isfield(f, "Domain")
        area = areaLabel(f.Domain) + ", ";
    end
    lines(end+1) = sprintf("  %d. [%s%s] %s", k, area, ...
        lower(f.Confidence), f.Summary); %#ok<AGROW>
    lines(end+1) = "     Recommended: " + f.RecommendedAction; %#ok<AGROW>
    ev = string(f.Evidence);
    ev = ev(strlength(ev) > 0);
    for e = ev
        lines(end+1) = "     Evidence: " + e; %#ok<AGROW>
    end
end
lines(end+1) = "";

lines(end+1) = "Fixes already tried:";
if isempty(options.FixesTried)
    lines(end+1) = "  (none given)";
else
    lines = [lines; "  - " + options.FixesTried(:)];
end

if isfield(report, "Progress") && hasProgress(report.Progress)
    p = report.Progress;
    lines = [lines; ""; "Since the earlier check:"
        "  Resolved: " + areaCount(p.Resolved)
        "  Still open: " + areaCount(p.StillOpen)
        "  New: " + areaCount(p.New)
        "  Not checked again: " + areaCount(p.NotRechecked)];
end

if isfield(report, "Notes") && ~isempty(report.Notes)
    lines = [lines; ""; "Notes from the checks:"; "  - " + reshape(report.Notes, [], 1)];
end
text = strjoin(lines, nl) + nl;
end

% ------------------------------------------------------------------------
function ports = portsFor(report, given)
% The ports named in the findings, unless the caller listed them.
if ~isempty(given)
    ports = given;
    return;
end
blob = "";
for k = 1:numel(report.Findings)
    f = report.Findings(k);
    blob = blob + " " + f.Summary + " " + strjoin(string(f.Evidence), " ");
end
ports = unique(string(regexp(char(blob), "COM\d+", "match")), "stable");
end

% ------------------------------------------------------------------------
function tf = hasProgress(p)
tf = ~isempty(p.Resolved) || ~isempty(p.StillOpen) || ~isempty(p.New) || ...
    ~isempty(p.NotRechecked);
end

% ------------------------------------------------------------------------
function s = areaCount(entries)
if isempty(entries)
    s = "none";
    return;
end
areas = strings(1, numel(entries));
for k = 1:numel(entries)
    parts = split(entries(k), "|");
    areas(k) = areaLabel(parts(1));
end
[u, ~, idx] = unique(areas, "stable");
counts = accumarray(idx(:), 1)';
items = u;
items(counts > 1) = u(counts > 1) + " (" + counts(counts > 1) + ")";
s = strjoin(items, ", ");
end

% ------------------------------------------------------------------------
function label = areaLabel(domain)
switch domain
    case "Provisioning"
        label = "hardware setup";
    case "SerialPort"
        label = "serial port";
    case "DCA1000Network"
        label = "DCA1000";
    case "RadarCfgFile"
        label = "configuration file";
    otherwise
        label = "other";
end
end

% ------------------------------------------------------------------------
function s = orNotGiven(s)
if s == ""
    s = "not given";
end
end

% ------------------------------------------------------------------------
function text = removeInternalIds(text)
% Evidence can carry raw error text; message identifiers stay internal.
text = regexprep(text, "\<[a-zA-Z]+(:[A-Za-z0-9_]+){2,}\>", "(internal identifier)");
end

% ------------------------------------------------------------------------
function text = redact(text, env)
% User folders first, then the user and computer names wherever they appear.
text = regexprep(text, "(?i)([A-Z]:[\\/](Users|Documents and Settings)[\\/])[^\\/\s""']+", ...
    "$1<user>");
if env.UserProfile ~= ""
    text = replace(text, env.UserProfile, "<user folder>");
end
% The computer name often contains the user name, so it goes first. Whole
% words only, so a short user name does not cut into other words.
for name = [env.HostName, env.UserName]
    if strlength(name) >= 2
        text = regexprep(text, "(?i)\<" + regexptranslate("escape", name) + "\>", ...
            "<redacted>");
    end
end
end

% ------------------------------------------------------------------------
function [path, existingSame] = nextFreeName(deps, folder, stem, content)
% First name that is free or already holds identical content; never clobber.
existingSame = false;
for k = 1:99
    if k == 1
        name = stem + ".txt";
    else
        name = stem + "_" + k + ".txt";
    end
    path = string(fullfile(folder, name));
    if ~deps.fileExists(path)
        return;
    end
    if deps.readText(path) == content
        existingSame = true;
        return;
    end
end
error("writeSupportSummary:noFreeName", ...
    "No free file name is left for the summary in %s.", folder);
end

% ------------------------------------------------------------------------
function p = fullPath(f)
p = string(f);
if ~startsWith(p, ["\\", "/"]) && isempty(regexp(char(p), '^[A-Za-z]:', "once"))
    p = string(fullfile(pwd, p));
end
p = strip(strrep(p, "/", filesep), "right", filesep);
end

% ------------------------------------------------------------------------
function deps = buildDefaultSummaryDependencies()
% Default provider wired to the real environment and file system. Unit
% tests pass their own struct with the same fields.
deps.environment = @environmentReal;
deps.now = @() datetime("now");
deps.fileExists = @(p) isfile(p);
deps.readText = @(p) string(fileread(p));
deps.writeText = @writeTextReal;
deps.protectedRoots = @protectedRootsReal;
end

% ------------------------------------------------------------------------
function env = environmentReal()
env = struct( ...
    "Release", string(version("-release")), ...
    "MatlabVersion", string(version), ...
    "RadarToolboxVersion", "not installed", ...
    "SupportPackageVersion", "not reported by MATLAB", ...
    "OS", string(computer), ...
    "HostName", string(getenv("COMPUTERNAME")), ...
    "UserName", string(getenv("USERNAME")), ...
    "UserProfile", string(getenv("USERPROFILE")));
v = ver("radar");
if ~isempty(v)
    env.RadarToolboxVersion = string(v(1).Version);
end
try
    pkgs = matlabshared.supportpkg.getInstalled;
    for k = 1:numel(pkgs)
        if contains(string(pkgs(k).Name), "mmWave", IgnoreCase=true)
            if isfield(pkgs(k), "InstalledVersion")
                env.SupportPackageVersion = string(pkgs(k).InstalledVersion);
            elseif isfield(pkgs(k), "Version")
                env.SupportPackageVersion = string(pkgs(k).Version);
            end
        end
    end
catch
    % Reading the installed list is best effort; the summary still helps.
end
end

% ------------------------------------------------------------------------
function roots = protectedRootsReal()
% Documented APIs only, so this script ships as plain .m.
roots = string(matlabroot);
try
    roots(end+1) = string(matlabshared.supportpkg.getSupportPackageRoot());
catch
    % No support package root; MATLAB's own folder is still protected.
end
% An empty root (for example a support package inside the MATLAB folder)
% would match every folder.
roots = lower(roots(strlength(roots) > 0));
end

% ------------------------------------------------------------------------
function writeTextReal(path, text)
fid = fopen(path, "w", "n", "UTF-8");
if fid < 0
    error("writeSupportSummary:writeFailed", "Could not write %s.", path);
end
closer = onCleanup(@() fclose(fid));
% fprintf honors the file's UTF-8 encoding; fwrite would write raw bytes.
fprintf(fid, "%s", text);
clear closer
end

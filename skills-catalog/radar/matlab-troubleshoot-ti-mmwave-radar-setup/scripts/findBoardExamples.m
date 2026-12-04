function varargout = findBoardExamples(options)
%findBoardExamples Find TI mmWave example pages for a board, live from the docs.
%   REPORT = findBoardExamples(BoardName=B) reads the Radar Toolbox example
%   list for the TI mmWave support package from the live MathWorks
%   documentation for the installed release (the same list the documentation
%   "Examples" page shows), and returns up to three example pages to start
%   from. It is the fallback when the matlab-read-documentation skill is not
%   available. Nothing is frozen in the skill: titles and links come from the
%   documentation at call time. When the page cannot be read, it returns no
%   examples and a Note; it never guesses a link.
%
%   Examples that only simulate the radar (digital-twin examples) and
%   Simulink deployment examples are left out. Examples that need a DCA1000
%   capture card are included only with IncludeCaptureCard=true. Examples
%   that name the board's device family are listed first.
%
%   REPORT = findBoardExamples(Name,Value) accepts:
%     BoardName          - Board the user uses, e.g. "AWR6843ISK" or
%                          "TI AWR6843ISK". Default "".
%     Release            - Documentation release, e.g. "R2026b". Default "":
%                          the installed MATLAB release. A release not yet on
%                          the web falls back to the current documentation.
%     MaxResults         - Examples to return, 1-10. Default 3.
%     IncludeCaptureCard - Include DCA1000 raw-data examples (set when a
%                          DCA1000 is in use). Default false.
%     Dependencies       - Injectable struct for testing: fetch (url -> text),
%                          installedRelease (() -> "R20xxy").
%
%   REPORT is a struct with the shared fields Domain ("Examples"),
%   Applicable, Findings, Notes, plus Examples, a struct array with fields
%   Title, Url, Summary, ExampleId and OpenCommand, and Source, the list
%   address that was read. ExampleId is the example's openExample name, for
%   example "timmwaveradar/GettingStartedTexasInstrumentsMmWaveRadarSensorsExample",
%   read from the example's own page at call time ("" when the page does not
%   show one); OpenCommand is the command to open it. Open an example only
%   after the user's yes, with openBoardExample.

%   Copyright 2026 The MathWorks, Inc.

arguments
    options.BoardName (1,1) string = ""
    options.Release (1,1) string = ""
    % mustBeInRange, not mustBeBetween: the skill supports releases before R2025a.
    options.MaxResults (1,1) double {mustBeInteger, mustBeInRange(options.MaxResults, 1, 10)} = 3 %#ok<MUSTINRANGE>
    options.IncludeCaptureCard (1,1) logical = false
    options.Dependencies = []
end

% Return the report only when asked, so a bare call does not print it.
report = findBoardExamplesImpl(options);
if nargout > 0
    varargout{1} = report;
end
end

% ------------------------------------------------------------------------
function report = findBoardExamplesImpl(options)
if isempty(options.Dependencies)
    deps = buildDefaultExampleDependencies();
else
    deps = options.Dependencies;
end
report = struct("Domain", "Examples", "Applicable", true, ...
    "Findings", emptyFindings(), "Notes", string.empty(1,0), ...
    "Examples", struct("Title", {}, "Url", {}, "Summary", {}, "ExampleId", {}, ...
    "OpenCommand", {}), "Source", "");

release = options.Release;
if release == ""
    release = deps.installedRelease();
end
versioned = "https://www.mathworks.com/help/releases/" + release + "/radar/";
current = "https://www.mathworks.com/help/radar/";

[text, base, failure] = readList(deps, versioned);
if failure == "notfound"
    [text, base, failure] = readList(deps, current);
    if failure == ""
        report.Notes(end+1) = "The documentation for " + release + " is not on " + ...
            "the web yet, so these examples come from the current documentation.";
    end
end
if failure ~= ""
    report.Notes(end+1) = fallbackNote(release);
    return;
end
report.Source = base + ListFile();

examples = parseSupportPackageExamples(text, base);
examples = filterExamples(examples, options.IncludeCaptureCard);
examples = rankByBoard(examples, options.BoardName);
if isempty(examples)
    report.Notes(end+1) = fallbackNote(release);
    return;
end
examples = examples(1:min(options.MaxResults, numel(examples)));
% Every example page shows exactly one open command, and
% all 12 verified names resolve and download. Read it from the page, so the
% name always matches the documentation; never build it from the title.
for k = 1:numel(examples)
    examples(k).ExampleId = pageExampleId(deps, examples(k).Url);
    if examples(k).ExampleId ~= ""
        examples(k).OpenCommand = "openExample(""" + examples(k).ExampleId + """)";
    end
end
if any([examples.ExampleId] == "")
    report.Notes(end+1) = "For an example with no open command, open it " + ...
        "from its documentation page (Open Live Script).";
end
report.Examples = examples;
end

% ------------------------------------------------------------------------
function id = pageExampleId(deps, url)
% The openExample name the example page shows ("" if unread or absent).
id = "";
try
    html = string(deps.fetch(url));
catch
    return;
end
tok = regexp(html, "openExample\(\s*(?:'|&#39;|&quot;|"")([A-Za-z0-9_]+/[A-Za-z0-9_]+)", ...
    "tokens", "once");
if ~isempty(tok)
    id = string(tok{1});
end
end

% ------------------------------------------------------------------------
function [text, base, failure] = readList(deps, base)
% failure is "" (read), "notfound" (HTTP 404), or "unreachable".
text = "";
failure = "";
try
    text = string(deps.fetch(base + ListFile()));
catch ME
    if contains(ME.message, "404")
        failure = "notfound";
    else
        failure = "unreachable";
    end
end
end

% ------------------------------------------------------------------------
function examples = parseSupportPackageExamples(text, base)
% The list nests categories (<cat>) holding examples (<ref>). Take only the
% TI mmWave support package category.
examples = emptyExamples();
start = strfind(text, '<cat target="mmwaveradar-support-package.html"');
if isempty(start)
    return;
end
block = categoryBlock(text, start(1));
refs = regexp(block, '<ref ([^>]*)>(.*?)</ref>', 'tokens');
for k = 1:numel(refs)
    attrs = refs{k}{1};
    target = attribute(attrs, "target");
    if target == ""
        continue;
    end
    summary = regexp(refs{k}{2}, '<sum>(.*?)</sum>', 'tokens', 'once');
    if isempty(summary)
        summary = "";
    else
        summary = cleanText(summary{1});
    end
    examples(end+1) = struct("Title", cleanText(attribute(attrs, "name")), ...
        "Url", base + target, "Summary", summary, ...
        "Family", attribute(attrs, "family"), "ExampleId", "", ...
        "OpenCommand", ""); %#ok<AGROW>
end
end

% ------------------------------------------------------------------------
function block = categoryBlock(text, startIndex)
% Text of the <cat> element starting at startIndex, through its closing tag.
tail = extractAfter(text, startIndex - 1);
tags = regexp(tail, '<cat\b|</cat>', 'match');
ends = regexp(tail, '<cat\b|</cat>', 'end');
depth = 0;
block = tail;
for k = 1:numel(tags)
    if tags(k) == "</cat>"
        depth = depth - 1;
        if depth == 0
            block = extractBefore(tail, ends(k) + 1);
            return;
        end
    else
        depth = depth + 1;
    end
end
end

% ------------------------------------------------------------------------
function examples = filterExamples(examples, includeCaptureCard)
keep = true(1, numel(examples));
for k = 1:numel(examples)
    words = lower(examples(k).Title + " " + examples(k).Summary);
    simulated = contains(words, "digital twin");
    simulink = examples(k).Family ~= "" && ~strcmpi(examples(k).Family, "MATLAB");
    captureCard = contains(words, ["dca1000", "raw adc"]);
    keep(k) = ~simulated && ~simulink && (includeCaptureCard || ~captureCard);
end
examples = examples(keep);
examples = rmfield(examples, "Family");
end

% ------------------------------------------------------------------------
function examples = rankByBoard(examples, boardName)
% Stable order: examples naming the board's family first, then getting-started
% and live-reading examples, then the rest.
if isempty(examples)
    return;
end
tokens = familyTokens(boardName);
score = zeros(1, numel(examples));
for k = 1:numel(examples)
    words = lower(examples(k).Title + " " + examples(k).Summary);
    if ~isempty(tokens) && contains(words, tokens)
        score(k) = score(k) + 2;
    end
    if contains(words, ["getting started", "read detections", "configure and read"])
        score(k) = score(k) + 1;
    end
end
[~, order] = sort(score, "descend");
examples = examples(order);
end

% ------------------------------------------------------------------------
function tokens = familyTokens(boardName)
% Lower-case tokens that identify the board's device family in example text,
% e.g. "AWR6843ISK" -> ["awr6843isk", "6843", "xwr68"].
name = lower(strtrim(erase(boardName, textBoundary("start") + "TI ")));
tokens = string.empty(1,0);
if name == ""
    return;
end
tokens(end+1) = name;
digits = regexp(name, '\d{4}', 'match', 'once');
if ~isempty(digits) && digits ~= ""
    tokens(end+1) = string(digits);
    tokens(end+1) = "xwr" + extractBefore(string(digits), 3);
end
end

% ------------------------------------------------------------------------
function value = attribute(attrs, name)
match = regexp(attrs, name + '="([^"]*)"', 'tokens', 'once');
if isempty(match)
    value = "";
else
    value = string(match{1});
end
end

% ------------------------------------------------------------------------
function s = cleanText(s)
% Drop markup, decode common entities, and collapse white space.
s = regexprep(string(s), '<[^>]+>', '');
s = replace(s, ["&amp;", "&lt;", "&gt;", "&quot;", "&#39;", "&apos;"], ...
    ["&", "<", ">", """", "'", "'"]);
s = regexprep(s, '&#\d+;|[^\x20-\x7E]', '');
s = strtrim(regexprep(s, '\s+', ' '));
end

% ------------------------------------------------------------------------
function note = fallbackNote(release)
note = "I could not read the example list from the MathWorks documentation. " + ...
    "Open the Radar Toolbox documentation for " + release + ", go to TI mmWave " + ...
    "Radar Sensors, and choose an example that connects to your board (not a " + ...
    "digital-twin example).";
end

% ------------------------------------------------------------------------
function f = ListFile()
% The list the documentation "Examples" page itself is built from.
f = "referencelist_example_cat.xml";
end

% ------------------------------------------------------------------------
function e = emptyExamples()
e = struct("Title", {}, "Url", {}, "Summary", {}, "Family", {}, "ExampleId", {}, "OpenCommand", {});
end

% ------------------------------------------------------------------------
function f = emptyFindings()
f = struct("Confidence", {}, "Classification", {}, "Summary", {}, ...
    "RecommendedAction", {}, "OfficialFixStep", {}, "Evidence", {});
end

% ------------------------------------------------------------------------
function deps = buildDefaultExampleDependencies()
deps.fetch = @(url) webread(url, weboptions(Timeout=20, ContentType="text"));
deps.installedRelease = @() "R" + string(version("-release"));
end

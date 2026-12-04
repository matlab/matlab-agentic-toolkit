function result = classifyInstallLog(text)
%classifyInstallLog Classify a third-party-software install-log failure.
%   RESULT = classifyInstallLog(TEXT) reads the text of the Hardware Setup
%   "Install Third-Party Software" log and classifies the likely failure cause
%   into one of three actionable buckets the support package itself does not
%   distinguish today (it surfaces only "no internet", a checksum mismatch, a
%   generic install return-code mismatch, or the raw exception text):
%
%     "Network"     - the download was blocked (proxy, DNS, timeout, TLS, HTTP
%                     error) before the installer could run.
%     "Permissions" - the installer launched but was denied elevation / admin
%                     rights (the drivers install with -runAsAdmin / pnputil).
%     "Antivirus"   - antivirus / endpoint protection quarantined or removed the
%                     downloaded installer or driver.
%     "Unknown"     - no decisive signal; the caller should fall back to the raw
%                     log and the manual-download steps.
%
%   This is a pure text classifier with no side effects, so it can be unit
%   tested against canned log fixtures without running an install. It matches
%   case-insensitive phrases that appear in real Windows installer/driver/
%   download error output; the matched phrases are the user's own log text,
%   not internal identifiers.
%
%   RESULT is a struct with fields:
%     Category - the winning bucket (string, one of the four above).
%     Scores   - struct of hit counts per bucket (Network/Permissions/Antivirus).
%     Evidence - string array of the matched log lines (deduplicated, capped).
%
%   The winner is the bucket with the most matched phrases; a tie or zero hits
%   yields "Unknown" so the caller never reports a cause it cannot support.

%   Copyright 2026 The MathWorks, Inc.

arguments
    text (1,1) string
end

networkPhrases = [ ...
    "could not resolve host", "unable to download", "download failed", ...
    "failed to download", "connection timed out", "connection timeout", ...
    "network is unreachable", "no internet", "proxy authentication", ...
    "proxy server", "407 proxy", "http error 4", "http error 5", ...
    "ssl certificate", "certificate verify failed", "getaddrinfo"];
permissionPhrases = [ ...
    "access is denied", "0x80070005", "requires elevation", ...
    "elevation required", "run as administrator", "administrator privileges", ...
    "permission denied", "not have permission", "error_access_denied", ...
    "pnputil failed", "the requested operation requires elevation"];
antivirusPhrases = [ ...
    "quarantine", "quarantined", "blocked by", "antivirus", ...
    "windows defender", "threat detected", "malware", "virus detected", ...
    "deleted by", "removed by", "endpoint protection", "operation did not complete"];

lines = splitlines(text);
lowerLines = lower(lines);

[netHits, netEvidence] = countHits(lines, lowerLines, networkPhrases);
[permHits, permEvidence] = countHits(lines, lowerLines, permissionPhrases);
[avHits, avEvidence] = countHits(lines, lowerLines, antivirusPhrases);

scores = struct("Network", netHits, "Permissions", permHits, "Antivirus", avHits);

counts = [netHits, permHits, avHits];
names = ["Network", "Permissions", "Antivirus"];
evidenceByBucket = {netEvidence, permEvidence, avEvidence};

[maxCount, idx] = max(counts);
% Require a strict single winner: zero hits, or a tie for the top, is Unknown.
if maxCount == 0 || sum(counts == maxCount) > 1
    category = "Unknown";
    evidence = string.empty(1,0);
else
    category = names(idx);
    evidence = evidenceByBucket{idx};
end

result = struct( ...
    "Category", category, ...
    "Scores", scores, ...
    "Evidence", evidence);
end

% ------------------------------------------------------------------------
function [hits, evidence] = countHits(lines, lowerLines, phrases)
hits = 0;
matched = false(numel(lines), 1);
for p = 1:numel(phrases)
    isMatch = contains(lowerLines, phrases(p));
    hits = hits + sum(isMatch);
    matched = matched | isMatch;
end
evidence = unique(strtrim(lines(matched)), "stable")';
evidence = reshape(evidence, 1, []);
if numel(evidence) > 5
    evidence = evidence(1:5);
end
end

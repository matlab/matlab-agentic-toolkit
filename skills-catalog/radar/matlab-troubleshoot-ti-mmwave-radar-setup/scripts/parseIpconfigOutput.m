function result = parseIpconfigOutput(text, expectedIP, options)
%parseIpconfigOutput Parse Windows adapter data for DCA1000 adapter diagnosis.
%   RESULT = parseIpconfigOutput(TEXT, EXPECTEDIP) parses the output of the
%   Windows "ipconfig" command (TEXT) and reports whether the expected DCA1000
%   host IP (EXPECTEDIP, e.g. "192.168.33.30") is configured, which adapter
%   holds it, whether the 192.168.33.x subnet is present on any adapter, and
%   whether a likely VPN adapter is shadowing that subnet.
%
%   RESULT = parseIpconfigOutput(TEXT, EXPECTEDIP, Format="json") parses a
%   JSON array of adapters instead, as produced by the PowerShell
%   Get-NetAdapter / Get-NetIPAddress query in diagnoseDCA1000Network. Each
%   element has fields Name, Description, Status, and IPv4 (string or array),
%   and optionally LinkSpeedBps (the adapter's receive link speed in bits
%   per second; null when the adapter has no link).
%   JSON field names and values do not depend on the Windows display language,
%   unlike ipconfig labels. Malformed JSON throws
%   parseIpconfigOutput:InvalidJson so the caller can fall back to ipconfig.
%
%   This is a pure text parser with no side effects, so it can be unit tested
%   against canned ipconfig output without touching a real network adapter.
%
%   RESULT is a struct with fields:
%     HostIPConfigured - true if EXPECTEDIP is assigned to some adapter.
%     MatchingAdapter  - name of the adapter holding EXPECTEDIP, or "".
%     SubnetPresent    - true if any adapter has an IPv4 in EXPECTEDIP's /24.
%     VPNShadowing     - true if a likely-VPN adapter holds an IPv4 in that /24.
%     Adapters         - struct array (Name, IPv4, IsLikelyVPN,
%                        MediaDisconnected, LinkSpeedBps) for all adapters.
%                        LinkSpeedBps is NaN when unknown (always for
%                        ipconfig text).
%     MatchingLinkSpeedBps - link speed of MatchingAdapter, or NaN.
%
%   ipconfig hides every address of a media-disconnected adapter (it prints
%   only "Media State ... : Media disconnected"), so a host IP set on an
%   unplugged adapter reads as HostIPConfigured=false here; the caller must
%   look up the configured address separately to tell the two apart. The JSON
%   format reports those addresses, but they are dropped the same way so both
%   formats give the caller identical results.

%   Copyright 2026 The MathWorks, Inc.

arguments
    text (1,1) string
    expectedIP (1,1) string
    options.Format (1,1) string {mustBeMember(options.Format, ["ipconfig", "json"])} = "ipconfig"
end

result = struct( ...
    "HostIPConfigured", false, ...
    "MatchingAdapter", "", ...
    "SubnetPresent", false, ...
    "VPNShadowing", false, ...
    "Adapters", struct("Name", {}, "IPv4", {}, "IsLikelyVPN", {}, ...
    "MediaDisconnected", {}, "LinkSpeedBps", {}), ...
    "MatchingLinkSpeedBps", NaN);

expectedSubnet = subnetPrefix(expectedIP);
if options.Format == "json"
    result = parseAdapterJson(result, text, expectedIP, expectedSubnet);
    return;
end
lines = splitlines(text);

currentHeader = "";
currentName = "";
currentIPs = string.empty(1,0);
currentDisconnected = false;
haveAdapter = false;

for i = 1:numel(lines)
    line = lines(i);
    header = adapterHeader(line);
    if header ~= ""
        if haveAdapter
            result = appendAdapter(result, currentName, currentHeader, currentIPs, ...
                currentDisconnected, expectedIP, expectedSubnet);
        end
        currentHeader = header;
        currentName = adapterDisplayName(header);
        currentIPs = string.empty(1,0);
        currentDisconnected = false;
        haveAdapter = true;
        continue;
    end
    if haveAdapter && contains(line, "Media disconnected", "IgnoreCase", true)
        currentDisconnected = true;
        continue;
    end
    ip = ipv4OnLine(line);
    if ip ~= "" && haveAdapter
        currentIPs(end+1) = ip; %#ok<AGROW>
    end
end
if haveAdapter
    result = appendAdapter(result, currentName, currentHeader, currentIPs, ...
        currentDisconnected, expectedIP, expectedSubnet);
end
end

% ------------------------------------------------------------------------
function result = appendAdapter(result, name, header, ips, disconnected, expectedIP, ...
    expectedSubnet, linkBps)
if nargin < 8
    linkBps = NaN;  % ipconfig text gives no link speed
end
isVPN = isLikelyVPNAdapter(header);
result.Adapters(end+1) = struct("Name", name, "IPv4", ips, "IsLikelyVPN", isVPN, ...
    "MediaDisconnected", disconnected, "LinkSpeedBps", linkBps);

if any(ips == expectedIP)
    result.HostIPConfigured = true;
    if result.MatchingAdapter == ""
        result.MatchingAdapter = name;
        result.MatchingLinkSpeedBps = linkBps;
    end
end
inSubnet = ips(startsWith(ips, expectedSubnet));
if ~isempty(inSubnet)
    result.SubnetPresent = true;
    if isVPN
        result.VPNShadowing = true;
    end
end
end

% ------------------------------------------------------------------------
function result = parseAdapterJson(result, text, expectedIP, expectedSubnet)
try
    adapters = jsondecode(char(text));
catch ME
    error("parseIpconfigOutput:InvalidJson", ...
        "Adapter data is not valid JSON: %s", ME.message);
end
if isempty(adapters) && ~iscell(adapters)
    return;     % "[]": no adapters
end
if iscell(adapters) && all(cellfun(@isstruct, adapters))
    % Elements whose fields differ decode as a cell array; elements missing
    % a field fail the field check below.
    try
        ordered = cellfun(@orderfields, adapters, "UniformOutput", false);
        adapters = [ordered{:}];
    catch
        adapters = {};
    end
end
if ~isstruct(adapters) || ~all(isfield(adapters, ["Name", "Description", "Status", "IPv4"]))
    error("parseIpconfigOutput:InvalidJson", ...
        "Adapter data does not have the expected Name, Description, Status, and IPv4 fields.");
end
for i = 1:numel(adapters)
    a = adapters(i);
    name = jsonText(a.Name);
    status = jsonText(a.Status);
    disconnected = strcmpi(status, "Disconnected");
    ips = jsonStrings(a.IPv4);
    if disconnected
        ips = string.empty(1,0);    % match ipconfig, which hides these
    end
    % An interface with no network adapter behind it (a VPN or dial-up
    % connection) has an empty status; loopback is the one benign case.
    vpnHint = name + " " + jsonText(a.Description);
    if status == "" && ~startsWith(name, "Loopback", "IgnoreCase", true)
        vpnHint = vpnHint + " Tunnel";
    end
    linkBps = NaN;
    if isfield(a, "LinkSpeedBps") && isnumeric(a.LinkSpeedBps) && isscalar(a.LinkSpeedBps)
        linkBps = double(a.LinkSpeedBps);
    end
    result = appendAdapter(result, name, vpnHint, ips, disconnected, ...
        expectedIP, expectedSubnet, linkBps);
end
end

% ------------------------------------------------------------------------
function s = jsonText(value)
% One string from a JSON scalar; "" for null or an empty value.
if isempty(value)
    s = "";
else
    s = strjoin(reshape(string(value), 1, []), ",");
end
end

% ------------------------------------------------------------------------
function s = jsonStrings(value)
% jsondecode gives char for one string, a cell array for several, and []
% for an empty array or null.
if isempty(value)
    s = string.empty(1,0);
else
    s = reshape(string(value), 1, []);
end
end

% ------------------------------------------------------------------------
function header = adapterHeader(line)
% An ipconfig adapter header starts at column 1, contains the word "adapter",
% and ends with a colon, e.g. "Ethernet adapter Ethernet 2:".
header = "";
tok = regexp(line, '^(\S.*\sadapter\s.*):\s*$', 'tokens', 'once');
if ~isempty(tok)
    header = strtrim(string(tok{1}));
end
end

% ------------------------------------------------------------------------
function name = adapterDisplayName(header)
parts = regexp(header, '\sadapter\s', 'split', 'once');
if numel(parts) == 2
    name = strtrim(string(parts(2)));
else
    name = header;
end
end

% ------------------------------------------------------------------------
function ip = ipv4OnLine(line)
ip = "";
if contains(line, "IPv4 Address", "IgnoreCase", true)
    m = regexp(line, '(\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3})', 'match', 'once');
    if ~isempty(m)
        ip = string(m);
    end
end
end

% ------------------------------------------------------------------------
function tf = isLikelyVPNAdapter(name)
vpnTokens = ["PPP", "VPN", "TAP", "TUN", "Tunnel", "WireGuard", ...
    "AnyConnect", "GlobalProtect", "OpenVPN", "ZScaler", "Pulse"];
tf = any(contains(name, vpnTokens, "IgnoreCase", true));
end

% ------------------------------------------------------------------------
function prefix = subnetPrefix(ip)
octets = regexp(ip, '^(\d{1,3}\.\d{1,3}\.\d{1,3})\.\d{1,3}$', 'tokens', 'once');
if isempty(octets)
    prefix = ip;
else
    prefix = string(octets{1}) + ".";
end
end

function result = parseFirewallRules(text, scope, options)
%parseFirewallRules Check Windows firewall rules for the DCA1000 UDP ports.
%   RESULT = parseFirewallRules(TEXT, SCOPE) parses the output of
%   "netsh advfirewall firewall show rule name=all verbose" (TEXT) and reports
%   whether an enabled, allow, UDP rule exists in each direction (inbound and
%   outbound) that covers the DCA1000 ports and IP scope described by SCOPE.
%
%   SCOPE is a struct with fields:
%     LocalIP  - expected local (host) IP, e.g. "192.168.33.30".
%     RemoteIP - expected remote (DCA1000) IP, e.g. "192.168.33.180".
%     Ports    - numeric vector of UDP ports, e.g. [4096 4098].
%     MatlabProgram - (optional) full path of the running MATLAB program,
%                e.g. fullfile(matlabroot, "bin", "win64", "MATLAB.exe").
%                A rule scoped to a program applies only when its program
%                (environment variables such as %ProgramFiles% expanded) is
%                this one; a rule for another MATLAB installation does not
%                affect this session. Without it, any program path that
%                contains "matlab" counts.
%
%   RESULT = parseFirewallRules(TEXT, SCOPE, Format="json") parses a JSON
%   array of rules instead, as produced by the PowerShell Get-NetFirewallRule
%   query in diagnoseDCA1000Network (the rule joined with its port, address,
%   application, and service filters). Each element has fields Name, Enabled
%   ("True"/"False"), Direction ("Inbound"/"Outbound"), Action, Protocol,
%   LocalPort, RemotePort, LocalAddress, RemoteAddress, Program, Package, and
%   Service, and optionally Profile ("Any", "Private", "Domain, Public", ...)
%   and Store ("Local" for a rule created on this PC, otherwise a policy
%   store); multi-valued ports and addresses are comma-joined. The same
%   matching rules apply. JSON values do not depend on the Windows display
%   language, unlike the netsh labels. JSON also names the app package of a
%   Store-app rule, so such a rule is excluded directly. Malformed JSON throws
%   parseFirewallRules:InvalidJson so the caller can fall back to netsh.
%
%   This is a pure text parser with no side effects, so it can be unit tested
%   against canned firewall output without querying the real firewall.
%
%   RESULT is a struct with fields:
%     InboundRulePresent  - true if a matching enabled inbound allow rule exists.
%     OutboundRulePresent - true if a matching enabled outbound allow rule exists.
%     MatchingRules       - string array of matching rule names.
%     MatchingRuleInfo    - struct array (Name, Direction "In"/"Out", Profile,
%                           Store) for the matching allow rules; Profile and
%                           Store are "" when the source does not give them.
%     BlockingRules       - struct array (Name, Direction, Profile, Program;
%                           Program "" for any program) of enabled
%                           block rules that cover this traffic: UDP or any
%                           protocol, at least one of the DCA1000 ports (or any
%                           port), the DCA1000 addresses (or any), and MATLAB
%                           or every program. A block rule overrides an allow
%                           rule in Windows Defender Firewall.
%
%   A rule matches when it is Enabled=Yes, Action=Allow, Protocol=UDP (or
%   "Any"), its LocalPort and RemotePort each cover every port in SCOPE.Ports
%   (or are "Any"), and its LocalIP / RemoteIP equal SCOPE.LocalIP /
%   SCOPE.RemoteIP (or "Any"). A rule scoped to a specific program other than
%   MATLAB, or to a Windows service, does not apply to MATLAB's DCA1000
%   traffic and is never counted -- otherwise any app's broad UDP rule (a
%   browser's mDNS rule, a DNS service rule) would hide a genuinely missing
%   DCA1000 rule. A rule must also be scoped to the DCA1000 traffic by at
%   least one IP or port: netsh does not print the app package of a Store-app
%   rule, so a fully unscoped rule cannot be told apart from one that only
%   applies to some other app.

%   Copyright 2026 The MathWorks, Inc.

arguments
    text (1,1) string
    scope (1,1) struct
    options.Format (1,1) string {mustBeMember(options.Format, ["netsh", "json"])} = "netsh"
end

result = struct( ...
    "InboundRulePresent", false, ...
    "OutboundRulePresent", false, ...
    "MatchingRules", string.empty(1,0), ...
    "MatchingRuleInfo", struct("Name", {}, "Direction", {}, "Profile", {}, "Store", {}), ...
    "BlockingRules", struct("Name", {}, "Direction", {}, "Profile", {}, "Program", {}));

if options.Format == "json"
    rules = rulesFromJson(text);
    for k = 1:numel(rules)
        result = evaluateRule(result, rules(k), scope);
    end
    return;
end

lines = splitlines(text);
rule = newRule();
haveRule = false;

for i = 1:numel(lines)
    [label, value] = labelValue(lines(i));
    if label == ""
        continue;
    end
    if lower(label) == "rule name"
        if haveRule
            result = evaluateRule(result, rule, scope);
        end
        rule = newRule();
        rule.Name = value;
        haveRule = true;
    elseif haveRule
        rule = assignField(rule, label, value);
    end
end
if haveRule
    result = evaluateRule(result, rule, scope);
end
end

% ------------------------------------------------------------------------
function rule = newRule()
rule = struct( ...
    "Name", "", "Enabled", "", "Direction", "", "Protocol", "", ...
    "LocalPort", "", "RemotePort", "", "LocalIP", "", "RemoteIP", "", ...
    "Program", "", "Service", "", "Action", "", "Package", "", ...
    "Profile", "", "Store", "");
end

% ------------------------------------------------------------------------
function rule = assignField(rule, label, value)
switch lower(label)
    case "enabled"
        rule.Enabled = value;
    case "direction"
        rule.Direction = value;
    case "protocol"
        rule.Protocol = value;
    case "localport"
        rule.LocalPort = value;
    case "remoteport"
        rule.RemotePort = value;
    case "localip"
        rule.LocalIP = value;
    case "remoteip"
        rule.RemoteIP = value;
    case "program"
        rule.Program = value;
    case "service"
        rule.Service = value;
    case "action"
        rule.Action = value;
    case "profiles"
        rule.Profile = value;
    case "rule source"
        if contains(value, "Local", "IgnoreCase", true)
            rule.Store = "Local";      % "Local Setting"
        else
            rule.Store = value;        % for example "Group Policy"
        end
end
end

% ------------------------------------------------------------------------
function result = evaluateRule(result, rule, scope)
if ~strcmpi(rule.Enabled, "Yes"), return; end
if strcmpi(rule.Action, "Block")
    result = evaluateBlockRule(result, rule, scope);
    return;
end
if ~strcmpi(rule.Action, "Allow"), return; end
if ~any(strcmpi(rule.Protocol, ["UDP", "Any"])), return; end
if ~appliesToMATLAB(rule, scope), return; end
if ~portsCovered(rule.LocalPort, scope.Ports), return; end
if ~portsCovered(rule.RemotePort, scope.Ports), return; end
if ~ipMatches(rule.LocalIP, scope.LocalIP), return; end
if ~ipMatches(rule.RemoteIP, scope.RemoteIP), return; end
if ~isScoped(rule), return; end

if ~any(result.MatchingRules == rule.Name)
    result.MatchingRules(end+1) = rule.Name;
end
result.MatchingRuleInfo(end+1) = struct("Name", rule.Name, ...
    "Direction", rule.Direction, "Profile", rule.Profile, "Store", rule.Store);
if strcmpi(rule.Direction, "In")
    result.InboundRulePresent = true;
elseif strcmpi(rule.Direction, "Out")
    result.OutboundRulePresent = true;
end
end

% ------------------------------------------------------------------------
function result = evaluateBlockRule(result, rule, scope)
% A block rule stops the traffic when it covers any part of it: UDP (or any
% protocol), at least one DCA1000 port in the local or remote port (or any
% port), addresses that include the DCA1000 scope (or any), and MATLAB or
% every program. Rules for other programs or services do not apply.
if ~any(strcmpi(rule.Protocol, ["UDP", "Any"])), return; end
if ~appliesToMATLAB(rule, scope), return; end
if ~(portsOverlap(rule.LocalPort, scope.Ports) && portsOverlap(rule.RemotePort, scope.Ports)), return; end
if ~ipMatches(rule.LocalIP, scope.LocalIP), return; end
if ~ipMatches(rule.RemoteIP, scope.RemoteIP), return; end
program = strtrim(rule.Program);
if strcmpi(program, "Any")
    program = "";
end
result.BlockingRules(end+1) = struct("Name", rule.Name, ...
    "Direction", rule.Direction, "Profile", rule.Profile, "Program", program);
end

% ------------------------------------------------------------------------
function tf = portsOverlap(portValue, ports)
% True when the rule's port value is any port or includes one of PORTS.
tf = false;
for p = 1:numel(ports)
    if portsCovered(portValue, ports(p))
        tf = true;
        return;
    end
end
end

% ------------------------------------------------------------------------
function tf = appliesToMATLAB(rule, scope)
% netsh omits the Program/Service lines for rules not scoped to one, and
% prints "Any" when explicitly unscoped. A program rule still applies when the
% program is MATLAB itself: this MATLAB when its path is known, otherwise any
% MATLAB. (Windows creates an inbound block rule for the MATLAB program when
% its firewall prompt is answered with Cancel.)
program = strtrim(rule.Program);
service = strtrim(rule.Service);
if program == "" || strcmpi(program, "Any")
    programOK = true;
elseif isfield(scope, "MatlabProgram") && strtrim(string(scope.MatlabProgram)) ~= ""
    programOK = strcmpi(expandEnvVars(program), strtrim(string(scope.MatlabProgram)));
else
    programOK = contains(program, "matlab", "IgnoreCase", true);
end
serviceOK = service == "" || strcmpi(service, "Any");
package = strtrim(rule.Package);     % JSON only; netsh never prints it
packageOK = package == "" || strcmpi(package, "Any");
tf = programOK && serviceOK && packageOK;
end

% ------------------------------------------------------------------------
function out = expandEnvVars(path)
% "%ProgramFiles%\MATLAB\..." -> "C:\Program Files\MATLAB\..." (read only).
out = string(path);
names = regexp(out, "%([^%]+)%", "tokens");
for k = 1:numel(names)
    value = string(getenv(names{k}{1}));
    if value ~= ""
        out = replace(out, "%" + names{k}{1} + "%", value);
    end
end
end

% ------------------------------------------------------------------------
function tf = isScoped(rule)
% True when at least one IP or port field narrows the rule (the caller has
% already checked that each narrowed field matches the DCA1000 scope).
fields = strtrim([rule.LocalIP, rule.RemoteIP, rule.LocalPort, rule.RemotePort]);
tf = any(fields ~= "" & ~strcmpi(fields, "Any"));
end

% ------------------------------------------------------------------------
function tf = portsCovered(portValue, ports)
value = strtrim(string(portValue));
if value == "" || strcmpi(value, "Any")
    tf = true;
    return;
end
covered = false(1, numel(ports));
tokens = strtrim(split(value, ","));
for p = 1:numel(ports)
    for t = 1:numel(tokens)
        tok = tokens(t);
        range = regexp(tok, '^(\d+)-(\d+)$', 'tokens', 'once');
        if ~isempty(range)
            lo = str2double(range{1});
            hi = str2double(range{2});
            if ports(p) >= lo && ports(p) <= hi
                covered(p) = true;
            end
        elseif tok == string(ports(p))
            covered(p) = true;
        end
    end
end
tf = all(covered);
end

% ------------------------------------------------------------------------
function tf = ipMatches(ruleIP, expectedIP)
value = strtrim(string(ruleIP));
if value == "" || strcmpi(value, "Any")
    tf = true;
    return;
end
% netsh may append a mask/range suffix, e.g. "192.168.33.30/32" or
% "192.168.33.30-192.168.33.30"; match on the leading address.
tf = startsWith(value, strtrim(string(expectedIP)));
end

% ------------------------------------------------------------------------
function rules = rulesFromJson(text)
% Decode the JSON rule array into the same rule structs the netsh path
% builds, mapping PowerShell's values onto the netsh vocabulary.
try
    decoded = jsondecode(char(text));
catch ME
    error("parseFirewallRules:InvalidJson", ...
        "Firewall rule data is not valid JSON: %s", ME.message);
end
rules = repmat(newRule(), 1, 0);
if isempty(decoded) && ~iscell(decoded)
    return;     % "[]": no rules
end
if ~iscell(decoded)
    if ~isstruct(decoded)
        error("parseFirewallRules:InvalidJson", ...
            "Firewall rule data is not an array of rule objects.");
    end
    decoded = num2cell(decoded);
end
required = ["Name", "Enabled", "Direction", "Action", "Protocol", ...
    "LocalPort", "RemotePort", "LocalAddress", "RemoteAddress"];
for k = 1:numel(decoded)
    r = decoded{k};
    if ~isstruct(r) || ~all(isfield(r, required))
        error("parseFirewallRules:InvalidJson", ...
            "Firewall rule data does not have the expected rule fields.");
    end
    rule = newRule();
    rule.Name = jsonText(r, "Name");
    rule.Enabled = mapValue(jsonText(r, "Enabled"), ["True", "False"], ["Yes", "No"]);
    rule.Direction = mapValue(jsonText(r, "Direction"), ["Inbound", "Outbound"], ["In", "Out"]);
    rule.Action = jsonText(r, "Action");
    rule.Protocol = jsonText(r, "Protocol");
    rule.LocalPort = jsonText(r, "LocalPort");
    rule.RemotePort = jsonText(r, "RemotePort");
    rule.LocalIP = jsonText(r, "LocalAddress");
    rule.RemoteIP = jsonText(r, "RemoteAddress");
    rule.Program = jsonText(r, "Program");
    rule.Service = jsonText(r, "Service");
    rule.Package = jsonText(r, "Package");
    rule.Profile = jsonText(r, "Profile");
    rule.Store = jsonText(r, "Store");
    rules(end+1) = rule; %#ok<AGROW>
end
end

% ------------------------------------------------------------------------
function s = jsonText(r, field)
% One comma-joined string from an optional JSON field; "" if absent or null.
s = "";
if isfield(r, field) && ~isempty(r.(field))
    s = strjoin(reshape(string(r.(field)), 1, []), ",");
end
end

% ------------------------------------------------------------------------
function value = mapValue(value, from, to)
idx = find(strcmpi(value, from), 1);
if ~isempty(idx)
    value = to(idx);
end
end

% ------------------------------------------------------------------------
function [label, value] = labelValue(line)
label = "";
value = "";
tok = regexp(line, '^([^:]+):\s*(.*)$', 'tokens', 'once');
if ~isempty(tok)
    label = strtrim(string(tok{1}));
    value = strtrim(string(tok{2}));
end
end

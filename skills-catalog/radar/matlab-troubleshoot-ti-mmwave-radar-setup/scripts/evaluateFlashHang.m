function result = evaluateFlashHang(elapsedSec, logSilenceSec, options)
%evaluateFlashHang Heuristic for a silently-stuck firmware-flash step.
%   RESULT = evaluateFlashHang(ELAPSEDSEC, LOGSILENCESEC) decides whether a
%   firmware-flash step launched from the mmWaveRadarSetup wizard looks hung.
%   A stuck flash produces NO error message at all (per the official
%   troubleshooting guidance), so the only available signal is wall-clock time
%   spent with zero forward progress: ELAPSEDSEC is how long the flash step has
%   been running and LOGSILENCESEC is how long since the flash log last changed.
%
%   This is a pure heuristic with no side effects or hardware/OS calls, so it
%   can be unit tested against synthetic timings. It never acts on the flash
%   process -- the caller only ever recommends the documented manual recovery
%   (Ctrl+C, relaunch mmWaveRadarSetup, re-verify SOP switch positions + board
%   reset); interrupting a flash incorrectly is destructive to board state.
%
%   RESULT = evaluateFlashHang(..., Name=Value) accepts:
%     NormalFlashSec      - a conservative upper bound on how long a healthy
%                           flash takes for this board/binary. Default 120.
%                           This is an order-of-magnitude guard, not a tuned
%                           per-board value; override it when the real figure
%                           for the connected board is known.
%     SilenceToleranceSec - how long the log may be silent during a healthy
%                           flash before silence counts as "no progress".
%                           Default 30.
%
%   The heuristic trips only when BOTH conditions hold: the step has run longer
%   than a healthy flash would AND the log has gone silent past the tolerance.
%   Either one alone (a slow-but-progressing flash, or a brief pause within a
%   normal run) is not enough -- that keeps the Likely-confidence finding from
%   firing on a flash that is merely slow.
%
%   RESULT is a struct with fields:
%     HangLikely     - true if the step looks hung.
%     ElapsedSec     - echo of ELAPSEDSEC.
%     LogSilenceSec  - echo of LOGSILENCESEC.
%     NormalFlashSec - the normal-duration guard that was used.
%     OvertimeFactor - ELAPSEDSEC / NormalFlashSec (how far past normal).

%   Copyright 2026 The MathWorks, Inc.

arguments
    elapsedSec (1,1) double {mustBeNonnegative}
    logSilenceSec (1,1) double {mustBeNonnegative}
    options.NormalFlashSec (1,1) double {mustBePositive} = 120
    options.SilenceToleranceSec (1,1) double {mustBePositive} = 30
end

overBudget = elapsedSec > options.NormalFlashSec;
stalledLog = logSilenceSec >= options.SilenceToleranceSec;

result = struct( ...
    "HangLikely", overBudget && stalledLog, ...
    "ElapsedSec", elapsedSec, ...
    "LogSilenceSec", logSilenceSec, ...
    "NormalFlashSec", options.NormalFlashSec, ...
    "OvertimeFactor", elapsedSec / options.NormalFlashSec);
end

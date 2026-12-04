function v = captureRateVerdict(bytesPerFrame, framePeriodSec, udpPacketDelayUs)
%captureRateVerdict Raw-data rate of a file against the DCA1000's send rate.
%   V = captureRateVerdict(BYTESPERFRAME, FRAMEPERIODSEC, UDPPACKETDELAYUS)
%   compares the raw data a radar configuration produces with what the
%   DCA1000 capture card can send at that packet delay. BYTESPERFRAME is the
%   raw bytes in one frame (all subframes), FRAMEPERIODSEC the frame period
%   in seconds (all subframes). Pure calculation, no side effects.
%
%   V is a struct with fields:
%     NeededMbps   - raw data rate the file produces.
%     CapacityMbps - rate the card sends at that delay.
%     Used         - NeededMbps / CapacityMbps.
%     Band         - "OK" (at most 80%), "NearLimit" (80-100%), "TooHigh".
%     FitsDelayUs  - largest packet delay (us) that keeps the file at 80% of
%                    the card's rate; below 5 (the smallest allowed), a
%                    shorter delay alone cannot make it fit.
%     FillMinutes  - for "TooHigh", rough minutes until the card's memory is
%                    full and its DDR_FULL and FPGA_ERR LEDs light; else NaN.
%
%   Measured on hardware (AWR2E44PEVM-P, 1 Gbps link): the card sends 1456-byte
%   packets at 1456 x 8 / (delay + 12.26 us) bit/s, within 0.03%. Above that,
%   it keeps sending at that rate and stores the excess in its memory (about
%   2 GB, estimated from the time its LEDs lit), with no LED or error until
%   the memory is full. At 60% and 77% of the rate, 300 s runs sent everything.

%   Copyright 2026 The MathWorks, Inc.

arguments
    bytesPerFrame (1,1) double {mustBePositive}
    framePeriodSec (1,1) double {mustBePositive}
    udpPacketDelayUs (1,1) double {mustBePositive}
end

v.NeededMbps = bytesPerFrame * 8 / framePeriodSec / 1e6;
v.CapacityMbps = 1456 * 8 / (udpPacketDelayUs + 12.26);
v.Used = v.NeededMbps / v.CapacityMbps;
v.FitsDelayUs = floor(1456 * 8 * 0.8 / v.NeededMbps - 12.26);
v.FillMinutes = NaN;
if v.Used > 1
    v.Band = "TooHigh";
    v.FillMinutes = 2^31 / ((v.NeededMbps - v.CapacityMbps) * 1e6 / 8) / 60;
elseif v.Used > 0.8
    v.Band = "NearLimit";
else
    v.Band = "OK";
end
end

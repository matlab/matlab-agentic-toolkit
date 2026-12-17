# Load a GNSS Capture and Prepare It for the Receiver

## Facts to establish before processing

| Fact | Why it matters | If unknown |
|------|----------------|------------|
| Signal type (GPS C/A, Galileo E1B, NavIC L5/S, …) | Selects the acquirer, tracker, PRN range and step time | Ask; do not guess from the file name |
| Sample rate (Hz) | `SampleRate` of every object; `SampleRate*1e-3` must be an integer | Ask; `.bb` files carry it |
| Complex baseband or real IF | Complex: `IntermediateFrequency = 0`. Real IF: set the IF, pass real samples | Ask |
| Intermediate frequency (Hz) | Acquisition searches `IF + FrequencyRange` | 0 for complex baseband |
| Duration (s) | Decides which stages can finish (position needs 35–60 s) | Compute `numel(x)/SampleRate` |
| Data format | Loader choice (below) | Ask |
| True receiver location (optional) | Only for reporting the position error | Report position only |

## Loaders

### Baseband file (`.bb`)

The file carries `SampleRate` and `CenterFrequency`. Read one processing step per
call:

```matlab
reader = comm.BasebandFileReader("capture.bb");
sampleRate = reader.SampleRate;           % from the file
reader.SamplesPerFrame = round(sampleRate*stepTime);
while ~isDone(reader)
    chunk = reader();                     % one step of complex baseband samples
    % ... feed the receiver state machine ...
end
release(reader)
```

The reader's properties are `Filename`, `SampleRate`, `CenterFrequency`,
`NumChannels`, `Metadata`, `SamplesPerFrame` and `CyclicRepetition`. The file
length and sample type are **not** properties. Get them from `info`:

```matlab
s = info(reader);                         % NumSamplesInData, DataType, NumSamplesRead
duration = s.NumSamplesInData/reader.SampleRate;
```

### Interleaved 16-bit I/Q binary

```matlab
fid = fopen("capture.iq","r");                        % REPLACE: path to the capture
raw = fread(fid,[2 Inf],"int16=>double");             % rows: I, Q
fclose(fid);
rxWaveform = complex(raw(1,:), raw(2,:)).';           % column vector
```

Scale does not matter to acquisition or tracking. Confirm the I/Q order and
sample type with the user (`int8`, `int16`, `float32` captures all exist).

### Real IF samples (single-channel front ends)

Many front ends write real 8-bit (or 2-bit packed) samples at an IF, for example
16.368 MHz with a 4.092 MHz IF. Keep them real and give both objects the IF:

```matlab
fid = fopen("capture.bin","r");                       % REPLACE: path to the capture
rxWaveform = double(fread(fid, Inf, "int8=>int8"));   % real samples, column vector
fclose(fid);
acq = gnssSignalAcquirer(SampleRate=16.368e6, IntermediateFrequency=4.092e6);
```

Set the same `IntermediateFrequency` on `gnssSignalTracker`. Front-end captures are
often around 40–45 dB-Hz, below what one 1 ms block detects; see
`receiver-common.md` § Weak-signal acquisition.

### MAT-file

```matlab
s = load("capture.mat");                  % REPLACE: path; check the variable names
rxWaveform = s.waveform(:);               % column vector
```

## Step slicing

```matlab
samplesPerStep = round(sampleRate*stepTime);    % stepTime: 1e-3 GPS/NavIC, 4e-3 Galileo
numSteps = floor(numel(rxWaveform)/samplesPerStep);
for istep = 1:numSteps
    chunk = rxWaveform((istep-1)*samplesPerStep + (1:samplesPerStep));
    % ... acquisition on the first step, tracking on every step ...
end
```

If `sampleRate*1e-3` is not an integer, resample first (for example with
`resample` to a rate such as 10.23 MHz) rather than truncating steps. Truncated
steps drift against the 1 ms code period.

## No capture available: get a test signal

- **Signal-level work** (acquire, track, bit sync): synthesize a few satellites
  directly. This pattern was verified to acquire and lock all four PRNs:

  ```matlab
  fs = 10.23e6; prn = [3 7 14 22]; dop = [2000 -1500 800 3200]; snrdB = -20;
  gen = gpsWaveformGenerator(SampleRate=fs, SignalType="legacy", PRNID=prn);
  numBits = 50;  samplesPerBit = fs*0.02;                 % 50 bits = 1 s
  bits = randi([0 1], numBits, numel(prn));
  tx = zeros(samplesPerBit*numBits, numel(prn));
  for k = 1:numBits
      tx((k-1)*samplesPerBit + (1:samplesPerBit),:) = gen(bits(k,:));
  end
  t = (0:size(tx,1)-1).'/fs;
  rxWaveform = sum(tx.*exp(1j*2*pi*t*dop),2) / sqrt(mean(abs(tx(:,1)).^2));
  rxWaveform = rxWaveform + sqrt(db2pow(-snrdB)/2)*complex(randn(size(rxWaveform)),randn(size(rxWaveform)));
  ```

  Random bits mean nav decode and position fail by design.
- **Decode or position**: the signal must carry real encoded ephemeris with
  consistent timing, and must be long enough (GPS ~50 s). Generate it with the
  `matlab-generate-gnss-waveform` skill (real navigation data, scenario mode), or
  reproduce the shipping end-to-end example, which generates its own signal in the
  same loop.

----

Copyright 2026 The MathWorks, Inc.

----

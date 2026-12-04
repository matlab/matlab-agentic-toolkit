# UserFunction Block Guide

## Constructor

```matlab
% TEMPLATE — not executable
ufBlock = bioinfo.pipeline.block.UserFunction(fcn, ...
    RequiredArguments=argNames, ...
    OutputArguments=outNames, ...
    NameValueArguments=nvNames)
```

| Parameter | Type | Purpose |
|-----------|------|---------|
| `fcn` | function handle, string, or char | The function to wrap |
| `RequiredArguments` | string or string array | Names of positional input arguments (become input ports) |
| `OutputArguments` | string or string array | Names of output arguments (become output ports) |
| `NameValueArguments` | string or string array | Names of optional name-value arguments (become optional input ports) |

## Port Names

- Input port names = `RequiredArguments` values
- Output port names = `OutputArguments` values
- NameValueArguments become optional input ports (`Required=false`): set `b.Inputs.<name>.Value`, connect from upstream, or pass in inputStruct. List them with `inputNames(P, IncludeOptional=true)`

```matlab
b = bioinfo.pipeline.block.UserFunction(@myFunc, ...
    RequiredArguments=["data", "threshold"], ...
    OutputArguments=["filtered", "count"], ...
    NameValueArguments="Verbose");

% Ports created:
% Inputs:  data, threshold, Verbose (optional)
% Outputs: filtered, count
```

## Function Patterns

### Anonymous Functions (simple cases)

```matlab
% Single-input, single-output
squareBlock = bioinfo.pipeline.block.UserFunction(@(x) x.^2, ...
    RequiredArguments="x", OutputArguments="squared");

% Multi-output (use deal or multiple return values)
statsBlock = bioinfo.pipeline.block.UserFunction(@(x) deal(mean(x), std(x)), ...
    RequiredArguments="x", OutputArguments=["avg", "sd"]);
```

### Named Functions on Path (recommended for complex logic)

Write a `.m` file and reference it:

```matlab
% helpers/filterByQuality.m
function [passed, failed] = filterByQuality(data, minQual)
    mask = data.Quality >= minQual;
    passed = data(mask, :);
    failed = data(~mask, :);
end
```

```matlab
addpath("helpers");
b = bioinfo.pipeline.block.UserFunction(@filterByQuality, ...
    RequiredArguments=["data", "minQual"], ...
    OutputArguments=["passed", "failed"]);
```

### Built-in MATLAB Functions

Many built-in functions work directly:

```matlab
% audioread returns [data, sampleRate]
audioBlock = bioinfo.pipeline.block.UserFunction(@audioread, ...
    RequiredArguments="filename", ...
    OutputArguments=["audioData", "sampleRate"]);

% readtable with one input, one output
tableBlock = bioinfo.pipeline.block.UserFunction(@readtable, ...
    RequiredArguments="filename", OutputArguments="data");
```

### NameValueArguments (optional parameters)

```matlab
b = bioinfo.pipeline.block.UserFunction(@myFilter, ...
    RequiredArguments="signal", ...
    OutputArguments="filtered", ...
    NameValueArguments=["Order", "Cutoff"]);

% Set values on the optional input ports (UserFunction has no Options property)
b.Inputs.Order.Value = 4;
b.Inputs.Cutoff.Value = 0.5;
```

NameValueArguments are passed to the function as name-value pairs after the required arguments.

## Key Properties

| Property | Purpose |
|----------|---------|
| `.Function` | The wrapped function (handle or name) |
| `.RequiredArguments` | Input argument names (settable; changing renames/adds ports) |
| `.OutputArguments` | Output argument names (settable; changing renames/adds ports) |
| `.NameValueArguments` | Optional argument names |
| `.Inputs` | Input port structure (use `fieldnames` to list) |
| `.Outputs` | Output port structure |
| `.Signature` | Function signature string |
| `.ForwardRunFolder` | If true, passes `RunFolder=<path>` as a trailing name-value argument (R2026a+) |

## ForwardRunFolder

`ForwardRunFolder` is a property, not a constructor argument (R2026a+). When true, the pipeline calls the function with a trailing `RunFolder=<path>` name-value argument, so the function must declare it. Use this when your function writes output files to the pipeline's results directory:

```matlab
b = bioinfo.pipeline.block.UserFunction(@saveResults, ...
    RequiredArguments="data", OutputArguments="outputFile");
b.ForwardRunFolder = true;

% saveResults.m
function outputFile = saveResults(data, options)
    arguments
        data
        options.RunFolder (1,1) string = "."
    end
    outputFile = fullfile(options.RunFolder, "results.mat");
    save(outputFile, "data");
end
```

## Common Patterns

### Data Transformation Chain

```matlab
readBlock = bioinfo.pipeline.block.UserFunction(@readtable, ...
    RequiredArguments="file", OutputArguments="rawData");
cleanBlock = bioinfo.pipeline.block.UserFunction(@rmmissing, ...
    RequiredArguments="rawData", OutputArguments="cleanData");
modelBlock = bioinfo.pipeline.block.UserFunction(@(data) fitlm(data, "Y ~ X1 + X2"), ...
    RequiredArguments="cleanData", OutputArguments="model");
```

### Fan-Out (one output to multiple blocks)

```matlab
% Reader outputs sampleRate used by both Filter and Writer
connect(P, "Reader", "Filter", ["sampleRate", "sampleRate"]);
connect(P, "Reader", "Writer", ["sampleRate", "sampleRate"]);
```

### Multiple Inputs from Different Blocks

```matlab
% Merger takes outputs from two different upstream blocks
connect(P, "BlockA", "Merger", ["result", "inputA"]);
connect(P, "BlockB", "Merger", ["result", "inputB"]);
```

## Troubleshooting

| Issue | Cause | Fix |
|-------|-------|-----|
| "Invalid argument name 'InputArguments'" | Wrong parameter name | Use `RequiredArguments` |
| "Name" becomes a NameValueArgument | UserFunction treats "Name" as a function NV pair | Set block name via `addBlock(P, block, "Name")` |
| Function not found at runtime | Helper file not on MATLAB path | `addpath("helpers")` before `run(P)` |
| Local-function handle fails with `UseParallel=true` | Workers can't see script-local functions | Use a `.m` file on the path (local functions work in serial runs) |
| Output types incompatible with downstream | Cell array vs scalar mismatch | Ensure output types match downstream block expectations |

----

Copyright 2026 The MathWorks, Inc.

----

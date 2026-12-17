# dlnetwork Code Generation

Generate C/C++ or CUDA code from a `dlnetwork` using MATLAB Coder or GPU Coder.
Covers target library selection, entry-point function patterns, and precision
routing.

## Target Library Decision Tree

```
Q1: What is the deployment target?
 ├── CPU (any architecture) ──────────────────── 'none'
 ├── GPU (plain CUDA, no third-party lib) ────── 'none' (recommended)
 │    (supports fp32; fp16 via ComputePrecision)
 ├── GPU with NVIDIA cuDNN ───────────────────── 'cudnn'
 │    (supports fp32, int8)
 └── GPU with NVIDIA TensorRT ────────────────── 'tensorrt'
      (supports fp32, fp16, int8)
```

For ARM Cortex-A/M deployment, see the `matlab-deploy-embedded-code` skill.

## Configuration Patterns

### CPU — 'none' target

```matlab
cfg = coder.config("mex");
cfg.DeepLearningConfig = coder.DeepLearningConfig("none");
```

Optional optimization on the `DeepLearningConfig` object (R2023b+):

```matlab
dlcfg = coder.DeepLearningConfig("none");
dlcfg.LearnablesCompression = "bfloat16";
cfg.DeepLearningConfig = dlcfg;
```

### GPU — 'none' target (recommended)

```matlab
cfg = coder.gpuConfig("mex");
dlcfg = coder.DeepLearningConfig("none");
cfg.DeepLearningConfig = dlcfg;
```

For fp16 inference using Tensor Cores (R2026a+, compute capability ≥7.5):

```matlab
cfg = coder.gpuConfig("mex");
dlcfg = coder.DeepLearningConfig("none");
dlcfg.ComputePrecision = "FP16";
cfg.DeepLearningConfig = dlcfg;
```

### GPU — cuDNN

```matlab
cfg = coder.gpuConfig("mex");
cfg.TargetLang = "C++";
dlcfg = coder.DeepLearningConfig("cudnn");
cfg.DeepLearningConfig = dlcfg;
```

Supported `dlcfg.DataType` values: `'fp32'` (default), `'int8'`.

### GPU — TensorRT

```matlab
cfg = coder.gpuConfig("mex");
cfg.TargetLang = "C++";
dlcfg = coder.DeepLearningConfig("tensorrt");
dlcfg.DataType = "fp16";
cfg.DeepLearningConfig = dlcfg;
```

Supported `dlcfg.DataType` values: `'fp32'` (default), `'fp16'`, `'int8'`.

For int8 with codegen-time calibration:

```matlab
dlcfg.DataType = "int8";
dlcfg.DataPath = "/path/to/calibration_images";
dlcfg.NumCalibrationBatches = 50;
```

## Other Target Libraries

The `'mkldnn'` (Intel MKL-DNN, aka oneDNN), `'arm-compute'`, and `'cmsis-nn'`
target libraries are also supported. For ARM deployment, see the
`matlab-deploy-embedded-code` skill.

## Entry-Point Patterns

### Loading the Network

Use `coder.loadDeepLearningNetwork` with a `persistent` variable:

| Form | Syntax | When to use |
|------|--------|-------------|
| MAT-file | `coder.loadDeepLearningNetwork("mynet.mat")` | Network saved with `save` |
| Function name | `coder.loadDeepLearningNetwork("getMyNetwork")` | Function on path that returns the dlnetwork |

### Checking Codegen Compatibility

Use `analyzeNetworkForCodegen` to check whether a dlnetwork is supported for
code generation before writing the entry-point:

```matlab
net = load("resnet18.mat").net;
analyzeNetworkForCodegen(net);
```

This reports unsupported layers, custom-layer issues, and other restrictions.

### Entry-Point Pattern

The recommended entry-point accepts numeric input, wraps it as a formatted
dlarray, calls predict, and returns numeric output with `extractdata`.
The model file path is passed as an argument and wrapped with `coder.Constant`
at codegen time.

```matlab
function scores = predictImage(modelFile, in)
%#codegen
persistent net
if isempty(net)
    net = coder.loadDeepLearningNetwork(modelFile);
end
dlIn = dlarray(single(in), "SSCB");
dlOut = predict(net, dlIn);
scores = extractdata(dlOut);
end
```

Codegen invocation:

```matlab
inputType = coder.typeof(single(0), [224 224 3 1]);
codegen -config cfg -args {coder.Constant("resnet18.mat"), inputType} predictImage
```

### Dimension Label Reference

| Label | Meaning | Common format strings |
|-------|---------|----------------------|
| S | Spatial | `"SSCB"` — image, `"SSC"` — single image |
| C | Channel | `"CB"` — feature vector |
| B | Batch | `"CBT"` — sequence |
| T | Time | |

### Prefer Numeric Types at the Entry-Point Boundary

Prefer numeric entry-point inputs and outputs, as in the pattern above. A
`dlarray` — formatted or unformatted — can also be an entry-point input or
output, and MATLAB Coder generates code for it:

```matlab
% Supported, but not recommended for a new entry point
function dlOut = foo(dlIn)
```

MathWorks documents this design as not recommended, because:

- A MATLAB Function block port cannot carry a `dlarray` — Simulink signals are
  numeric. A `dlarray` used only inside the block body is fine.
- The generated standalone interface takes a `dlarray` struct (or class) rather
  than a plain array, so C/C++ callers must fill it. In the measured fixed-size
  builds (R2026a, R2026b) it is `struct { float Data[N]; }` — `coder::dlarray`
  in C++ — with no format member; the labels are fixed at code generation.

If an existing working build already uses a `dlarray` boundary — the MathWorks
restart-based example does — keep it rather than changing the interface.

**What `predict` accepts in generated code.** Through R2026a, the input that
reaches `predict` must be a formatted `dlarray`: an unformatted one fails with
`Input dlarray argument to 'predict' method must be a formatted dlarray.`, a
numeric one with `Input data argument to predict must be dlarray type.`, and
`InputDataFormats` is not supported for code generation. Starting in R2026b,
with `TargetLibrary="none"` only, `predict` in generated code also accepts an
unformatted `dlarray` or a numeric array, including with
`coder.ai.enableParameterUpdate`. Without `InputDataFormats`, such an input is
read in the network's own input layout — batch-by-channel for a
`featureInputLayer`, so `[1 8]`, not `[8 1]` — and a mismatch fails with
`Invalid size of channel dimension`. Pass `InputDataFormats` (and, if needed,
`OutputDataFormats`) when the array is laid out differently. Library-based
targets still require a formatted `dlarray` in R2026b — the error then names the
library and suggests `'none'` — and still reject `InputDataFormats`.
These rules concern `predict`'s input, not the entry-point boundary: an
unformatted `dlarray` can cross the boundary on either release and either kind
of target. Whether it must be formatted before it reaches `predict` follows the
rules above — required on library-based targets in every release and with
`TargetLibrary="none"` through R2026a, optional with `"none"` from R2026b.

## Precision and Quantization Routing

### Precision Compatibility

| Target Library | fp32 | fp16 | bfloat16 | int8 |
|---------------|------|------|----------|------|
| `'none'` (CPU) | Yes | No | Yes (`LearnablesCompression`, R2023b+) | No |
| `'none'` (GPU) | Yes | Yes (`ComputePrecision='FP16'`, R2026a+, compute capability ≥7.5) | No | No |
| `'cudnn'` | Yes | **NO** (silently accepts, fails at codegen) | No | Yes |
| `'tensorrt'` | Yes | Yes (`DataType='fp16'`, compute capability ≥7.5) | No | Yes (`DataType='int8'` + calibration) |

### FP16 Routing

**cuDNN trap:** Setting `DataType = 'fp16'` on a cuDNN config is accepted without
error, but codegen fails with "Parameter value must be fp32, int8."

Correct FP16 options:
- **GPU with 'none':** `coder.DeepLearningConfig("none")` with `dlcfg.ComputePrecision = "FP16"` (requires compute capability ≥7.5, R2026a+)
- **GPU with TensorRT:** `coder.DeepLearningConfig("tensorrt")` with `dlcfg.DataType = "fp16"` (requires compute capability ≥7.5)
- **CPU:** FP16 inference is NOT supported.

### INT8 with TensorRT

Provide the original fp32 network. Set `DataType="int8"`, `DataPath`, and
`NumCalibrationBatches` on the TensorRT `DeepLearningConfig`. TensorRT
calibrates during build.

## Support Package Requirement

"MATLAB Coder Interface for Deep Learning" support package is required for ALL
deep learning code generation targets including 'none'. For GPU targets
('none' with `gpuConfig`, 'cudnn', 'tensorrt'), also install "GPU Coder
Interface for Deep Learning".

----

Copyright 2026 The MathWorks, Inc.

----

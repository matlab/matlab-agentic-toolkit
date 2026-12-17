# Update a Deployed Network's Parameters (Restart-Based, After Code Generation)

Swap retrained weights into an already-generated network by **rewriting the binary
parameter files** that the generated code reads, using
`coder.regenerateDeepLearningParameters` (R2021b+). No `codegen` re-run, no
recompile, no relink, and no change to the entry-point function.

This is the **restart-based** (post-code-generation) path. It requires a
library-based deep learning target. Regeneration is **not supported for
`TargetLibrary="none"`** — a `none` build fails with
`dlcoder_spkg:postCodegenUpdate:UnsupportedTargetLibForUpdate`. For `none`
builds, use the runtime path in
`references/runtime-parameter-update-workflow.md` instead.

Regeneration replaces files on disk. It is **not** a live update: a network
already initialized in memory keeps its old parameters until the owning process or
MEX is reinitialized (step 3).

## Supported target libraries

| `TargetLibrary` | Product | Restart-based regeneration |
|-----------------|---------|----------------------------|
| `mkldnn` | MATLAB Coder Interface for Deep Learning | Supported |
| `cudnn` | GPU Coder Interface for Deep Learning | Supported |
| `tensorrt` | GPU Coder Interface for Deep Learning | Supported |
| `arm-compute` | MATLAB Coder Interface for Deep Learning | Supported (R2021b+) |
| `cmsis-nn` | MATLAB Coder Interface for Deep Learning | INT8 only — see the note below |
| `none` | MATLAB Coder / GPU Coder | **Not supported** through this workflow, refer `references/runtime-parameter-update-workflow.md`| 

**INT8 restrictions.** Regeneration is refused for INT8 code generated from a
configuration object that carries calibration results
(`GlobalQuantizationNotSupported`) and for INT8 on `tensorrt`
(`TensorRTQuantizationNotSupported`). This bears on `cmsis-nn`: its
`coder.CMSISNNConfig` has a read-only `DataType` of `int8` and a
`CalibrationResultFile` property, so a calibrated `cmsis-nn` build falls under the
first restriction. For any library not listed above, let the user's own diagnostic
decide rather than promising either outcome — `UnsupportedTargetLibForUpdate` names
the library it rejected.

## When to use it

- The network was deployed with a library-based target —
  `cfg.DeepLearningConfig = coder.DeepLearningConfig(TargetLibrary="mkldnn")`, or
  any other supported library — and has been **retrained** with the **same
  architecture**; only the values of the learnables changed.
- Weights must be refreshed in the field without shipping a new binary.
- A MEX function's weights must be updated without re-running `codegen` (fast
  retrain–evaluate loop).
- The user asks about `coder.regenerateDeepLearningParameters`.

## When NOT to use it

- **Builds made with `coder.DeepLearningConfig(TargetLibrary="none")`** — use
  `references/runtime-parameter-update-workflow.md`.
- **The architecture changed** — any layer added, removed, resized, or *renamed*,
  or any change to a non-learnable property. The build's architecture hash no
  longer matches, so re-run `codegen`.
- **The MATLAB release changed** since the build folder was generated
  (`VersionMismatch`). Re-running `codegen` in the new release produces a new
  binary, so a release upgrade is a redeploy — ship the new artifact and its new
  parameter files together — not a weight refresh.
- **A live update of a running process** — this path cannot do it.
- **PyTorch (`.pt2`) or LiteRT (`.tflite`) models** — different object model; see
  `references/pytorch-workflow.md` / `references/litert-workflow.md`.

## 1. Locate the generated-code folder

The second argument is the **folder** that `codegen` produced, the one containing
`networkParamsInfo_*.bin`:

- MEX — `codegen/mex/<entryPoint>`
- Library or executable — `codegen/lib/<entryPoint>`, `codegen/exe/<entryPoint>`

Keep that folder from the original `codegen` run. It is the update artifact;
without it there is nothing to regenerate.

## 2. Call `coder.regenerateDeepLearningParameters`

```matlab
parameterFiles = coder.regenerateDeepLearningParameters(netRetrained, buildFolder);
```

The first argument is the retrained network — a `dlnetwork`, or a legacy
`DAGNetwork` or `SeriesNetwork`. The function rewrites the parameter files in
place and **returns a cell array of the names of the files it wrote** —
learnables, plus state files if the network has state. Deploy exactly the files it
names; the names depend on the network, so take them from the return value rather
than assuming any pattern. They are file names, not full paths, so resolve them
against the build folder: `fullfile(buildFolder, parameterFiles{k})`.

Argument order matters — passing the folder first fails with
`InvalidNetworkInput`.

### Name-value arguments

| Option | Default | Use when |
|--------|---------|----------|
| `NetworkName` | `' '` | The build folder contains generated code for more than one network. |
| `OverrideParameterFiles` | `false` | A **MEX** build folder was moved or copied from where `codegen` created it — and only then. |

**`NetworkName`** is the name of the **C++ class for the network in the generated
code**, not the MAT-file name, the variable name, or the entry-point name. Read it
from the code generation report or the generated source; it also appears in the
`networkParamsInfo_<name>.bin` filename. Do not guess it: matching is looser than
exact equality, so a short value can select more networks than intended. A value
that matches nothing fails with `NoParamsInfoFileForNetworkName`; a value that
selects a network whose architecture differs from the one passed fails with
`IncorrectNetworkHash`.

```matlab
coder.regenerateDeepLearningParameters(netAlpha, buildFolder, NetworkName="alpha0_0");
coder.regenerateDeepLearningParameters(netBravo, buildFolder, NetworkName="bravo0_0");
```

In a multi-network folder the returned list can name files belonging to networks
that were not rewritten — only the network you passed is updated — so pass
`NetworkName` once per network and check that each returned list holds only that
network's files. If a call without `NetworkName` has already run, do not pick one
network's files out of its list by name: repeat the call with `NetworkName` and
deploy the list that call returns as one complete set (section 4).

**`OverrideParameterFiles=true`** addresses one situation only: a generated MEX
and its code-generation folder were relocated, so regeneration reports
`CodegenDirectoryMismatch`. It lets the call proceed by writing through to the
**original** code-generation location — so resolve the returned file names against
that original folder, not the copy. It is ignored for standalone code (warning
`IgnoreOverrideParameterFiles`), and it does not bypass the architecture hash, a
release mismatch, an invalid `NetworkName`, or an unsupported target library.

## 3. Reinitialize the deployed artifact

Replacing files on disk does not touch a network already loaded in memory.

**MEX** — unload it, then reinvoke. The function prints this reminder itself
(`CallClearMex`):

```matlab
clear predictDeployed_mex
```

**Standalone executable** — a newly started process reads the updated files during
network initialization. Stop every running instance, deploy the new files, then
start a new process. No rebuild or relink is needed.

**Shared or static library** — restart or explicitly reinitialize the host process
that owns the generated network instance, so the network object is constructed
again.

## 4. Ship the parameter files to the target

Copy the files named in the returned list as one complete set. Place them at the
location the original working deployment used — the generated code resolves the
parameter files through a generated path interpreted against the **process working
directory** (for example `./codegen/exe/<entryPoint>/` for an MKL-DNN exe), so
launching from a different directory produces *"Unable to find the
`cnn_...bin` binary file"*. Check the generated report, generated source, or
packaging output for the actual lookup location of the build in hand.

When the target is a remote board reached through a hardware object — `jetson`
for a `cudnn`/`tensorrt` build, `raspi` otherwise — `putFile` performs the copy.
Deploying the files is outside this API's scope; use whatever mechanism the
original deployment used.

`networkParamsInfo_*.bin` is host-side metadata used only by
`coder.regenerateDeepLearningParameters`. It never appears in the returned list
and the deployed program does not need it, but it must stay in the build folder on
the host — regeneration fails without it.

## Diagnostics

All identifiers are in the `dlcoder_spkg:postCodegenUpdate:` namespace.

| Identifier | Cause | Fix |
|------------|-------|-----|
| `UnsupportedTargetLibForUpdate` | The build used `TargetLibrary="none"` | Re-generate with a library-based target, or use the runtime-update path |
| `IncorrectNetworkHash` | Architecture changed since code generation — layer added, removed, resized or renamed, or a non-learnable property changed; also raised when `NetworkName` selects a different network | Re-run `codegen`, or pass the matching network |
| `NoParamsInfoFile` | Wrong folder passed, or `networkParamsInfo_*.bin` is missing | Pass the actual generated-code folder |
| `NoParamsInfoFileForNetworkName` | `NetworkName` matches no generated network | Take the generated C++ class name from the report or generated source |
| `MultipleParamsInfoFile` | Ambiguous multi-network build folder | Pass `NetworkName` |
| `CodegenDirectoryMismatch` | MEX build folder was moved or copied | `OverrideParameterFiles=true`, or regenerate in the original location |
| `IgnoreOverrideParameterFiles` (warning) | `OverrideParameterFiles` passed for standalone code | Drop the option; it is MEX-only |
| `InvalidNetworkInput` | First argument was not a network | Argument order is `(net, buildFolder)` |
| `NoParamsRegenerated` | The network has no parameters the target library stores in files | Nothing to update |
| `IncorrectCharactersRead` | `networkParamsInfo_*.bin` is corrupted or truncated | Re-run `codegen` |
| `VersionMismatch` | Build folder was generated by a different MATLAB release | Use the original environment, or re-run `codegen` in the current release |
| `GlobalQuantizationNotSupported` | INT8 build carried `dlquantizer` calibration results | Re-run `codegen` without the calibration results |
| `TensorRTQuantizationNotSupported` | INT8 + `tensorrt` | Re-run `codegen` |
| `CallClearMex` (informational) | Always printed for MEX | `clear <fcn>_mex` before the next call |

These checks run before anything is written, so a refused call leaves the existing
parameter files unchanged — a failed refresh cannot leave a half-updated
deployment. Only learnables and state can be refreshed this way; anything else
means re-running `codegen`.

If the deployed artifact still produces the old output and the call returned
successfully, suspect reinitialization before regeneration: an unloaded MEX, an
unrestarted process, stale files at the runtime location, or a test input that
cannot distinguish the two networks.

## Key Functions

| Function | Purpose | Package | Since |
|----------|---------|---------|-------|
| `coder.regenerateDeepLearningParameters` | Rewrite the generated parameter files for a retrained network without re-running `codegen`; **returns** the file names written | MATLAB Coder Interface for Deep Learning / GPU Coder Interface for Deep Learning | R2021b |
| `coder.DeepLearningConfig` | Sets the target library at code generation time, which is the precondition for this path — any supported library, never `none`. For how to configure it, see the main skill | MATLAB Coder | R2018b |

Use `coder.regenerateDeepLearningParameters` for **both** MATLAB Coder and GPU
Coder configurations. There is no `gpucoder` alias — the function ships in the
support-package folder shared by the two deep learning interfaces.

## Pattern: MEX retrain loop

Generate the MEX once, with a library-based target. For the configuration and
`codegen` call, follow the main skill — `SKILL.md` and
`references/codegen-workflow.md`. Everything below is what repeats after each
retrain:

```matlab
buildFolder = fullfile(pwd, "codegen", "mex", "predictDeployed");

netRetrained = trainMyNetwork();                 % same architecture!

coder.regenerateDeepLearningParameters(netRetrained, buildFolder);

clear predictDeployed_mex                          % MANDATORY for MEX
mexOut  = predictDeployed_mex(im);                 % numeric in, numeric out
hostOut = extractdata(predict(netRetrained, dlarray(im, "SSCB"))); % REPLACE: your entry point's data format
assert(isequal(size(mexOut), size(hostOut)))
assert(max(abs(double(mexOut(:)) - double(hostOut(:)))) < 1e-5)
```

This assumes the recommended numeric entry point, which applies `extractdata`
itself, so `mexOut` is already numeric — do not call `extractdata` on it (a no-op
from R2026a, an error in earlier releases). If the entry point instead takes and
returns a formatted `dlarray` — the shape the MathWorks example uses — `im` is a
formatted `dlarray` and both outputs are `dlarray`, so extract both. Either way,
what reaches `predict` must be a formatted `dlarray`: this path needs a
library-based target, and those reject unformatted and numeric input to
`predict` on every release, R2026b included:

```matlab
mexOut  = predictDeployed_mex(im);                 % im, mexOut: formatted dlarray
hostOut = predict(netRetrained, im);
assert(max(abs(double(extractdata(mexOut)) - double(extractdata(hostOut))), [], "all") < 1e-5)
```

A MEX build needs no file copying — the MEX reads the build folder in place, which
is why the loop above ignores the return value. For a standalone exe the call is
the same against `codegen/exe/<entryPoint>`, but deployment matters: capture the
output, stop the process, copy the files it named to the target, then start a new
process.

## Conventions

- Decide restart-based vs. runtime **before** generating code; the target
  library choice is not reversible without a `codegen` re-run.
- Keep the original build folder — it is the update artifact.
- Pass the whole retrained network; never hand-map, hand-edit, rename, or mix
  parameter files across runs.
- Deploy the files the call returns, resolved against the build folder.
- In a multi-network build folder, always pass a verified `NetworkName`.
- Reserve `OverrideParameterFiles` for the relocated-MEX case.
- Always reinitialize: `clear <fcn>_mex` for MEX, stop and restart the process for
  an exe, service, container, or library host.
- Preserve the runtime file layout of the original working deployment.

## Common Mistakes

| Mistake | Why it fails | Correct approach |
|---------|--------------|------------------|
| Expecting restart-based regeneration to work on a `TargetLibrary="none"` build | Not supported: `UnsupportedTargetLibForUpdate` | Use a library-based target, or `coder.ai.enableParameterUpdate` (runtime path) |
| Adding `coder.ai.enableParameterUpdate` to an entry point built with a library-based target | Codegen error: "…does not support online update of learnables. Consider using target library 'none'." | Remove the call; the restart-based path needs no entry-point change |
| Not calling `clear <fcn>_mex` | The loaded MEX keeps the old weights and silently returns stale results | `clear <fcn>_mex` before the next call |
| Expecting a running process to pick up the new files | Replacing files does not touch an initialized network | Stop the process, deploy, start a new process |
| Renaming a layer, or changing a hyperparameter, during retraining | `IncorrectNetworkHash` — the hash covers layer names and properties, not just sizes | Keep the architecture identical, or re-run `codegen` |
| Passing the build folder as the first argument | `InvalidNetworkInput` | The order is `(net, buildFolder)` |
| Using `OverrideParameterFiles=true` as a general fix | It addresses relocated MEX folders only | Diagnose the actual cause first |
| Upgrading MATLAB and reusing the old build folder | `VersionMismatch` | Use the original environment, or re-run `codegen` |
| Guessing `NetworkName` | It is the generated C++ class name, and matching is looser than exact equality | Read it from the code generation report or generated source |
| Picking deployment files by name pattern or timestamp instead of using the returned list | Every file is rewritten on every call, so timestamps prove nothing, and names vary by network and target | Deploy the file names the call returned |
| Shipping `networkParamsInfo_*.bin` to the target | It is host-side regeneration metadata | Keep it in the build folder on the host |
| Hand-editing a parameter file, or expecting one file per `net.Learnables` row | Batch-norm is folded into the convolution; LSTM input and recurrent weights share one file | Always regenerate from the full network |

## Related references

- `references/runtime-parameter-update-workflow.md` — the **runtime** update path
  (`coder.ai.enableParameterUpdate`, `TargetLibrary="none"`). Use it when the
  weights must change while the program keeps running.
- `references/dlnetwork-codegen.md` — target library selection and `dlnetwork`
  entry-point patterns, including `dlarray` formatting at the entry-point
  boundary.
- `references/codegen-workflow.md` — MEX-first / verify / lib-exe code generation
  steps.
- `references/dnn-codegen-options.md` — `DeepLearningConfig` and
  `LargeConstantGeneration` framing for DNN inference.

----

Copyright 2026 The MathWorks, Inc.

----

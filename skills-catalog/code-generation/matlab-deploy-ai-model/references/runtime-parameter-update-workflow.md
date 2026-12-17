# Deploy a Network with Runtime-Updatable Parameters

Make a deployed `dlnetwork`'s learnables updatable at run time in generated
C/C++ or CUDA code, so new weights can be loaded in the field **without
regenerating or recompiling** the code.

This takes **two** pieces, and both are required:

1. **Enable** update — `coder.ai.enableParameterUpdate` (R2025a+) in the codegen
   entry-point, which makes the learnables writable in the generated code.
2. **Deliver** the new weights — assign them into `net.Learnables.Value`, either
   from a `.coderdata` file (`coder.write` / `coder.read`) or from an entry-point
   argument. See [Refresh the parameters after deployment](#5-refresh-the-parameters-after-deployment).

Enabling update on its own does nothing observable: without step 2 the deployed
network keeps its original weights forever. New parameter *values* come from
retraining in MATLAB — `coder.write`/`coder.read` is the transport, not the source.

This reference covers **runtime** update — the library-free
(`TargetLibrary="none"`) path where a running executable reloads weights without
regenerating code. There is also a **restart-based** (post-code-generation)
update path for **library-based** targets (mkldnn, cuDNN, TensorRT, ARM Compute,
CMSIS-NN) via `coder.regenerateDeepLearningParameters`, documented in
`references/restart-based-parameter-update-workflow.md`. The two are mutually
exclusive on target library: restart-based requires a library-based target,
runtime requires `TargetLibrary="none"`. Choose before generating code.

This is a **native-`dlnetwork` workflow**, distinct from the `.pt2`/`.tflite`
load-and-invoke path this skill documents elsewhere. Use it when the source is a
`dlnetwork` in MATLAB whose weights must change after deployment.

## When to use this workflow

This workflow applies **only** to library-free code generation — the
**`TargetLibrary="none"`** target (generic C/C++ or plain CUDA). It is the single
supported target for runtime parameter update; if you are generating code
for a third-party DL library (cuDNN, TensorRT, mkldnn), this workflow
does not apply — see [When NOT to use it](#when-not-to-use-it).

- You want to update a deployed network's weights/learnables/parameters at run
  time without regenerating the generated code.
- You are writing the codegen entry-point (design) function for a `dlnetwork`
  whose weights must change after deployment.
- You need to know which layers in a network support runtime parameter update.
- Codegen fails with: *"Code generation does not support using
  `coder.ai.enableParameterUpdate` for layer 'X'."*
- You need to replace an unsupported layer with a custom layer so
  the whole network becomes updatable.

## When NOT to use it

- **Deploying a PyTorch (.pt2) or LiteRT (.tflite) model** — use the
  PyTorch/LiteRT workflows (`references/pytorch-workflow.md`,
  `references/litert-workflow.md`); those have a different object model and load
  APIs.
- **Training or fine-tuning** the network that produces the new weights.
- **Restart-based** (post-code-generation) parameter update for **library-based**
  targets (mkldnn, cuDNN, TensorRT, ARM Compute, CMSIS-NN) via
  `coder.regenerateDeepLearningParameters` — use
  `references/restart-based-parameter-update-workflow.md`. That path needs no
  entry-point changes at all; this workflow is for **runtime**, library-free
  update.

## Workflow

### 1. Write the design (entry-point) function

Create a codegen entry-point that loads the network into a `persistent`
variable, enables parameter update, and runs `predict`. This is the core
pattern — see [Pattern: Runtime-update design file](#pattern-runtime-update-design-file).

The critical rules:
- **Capture the return value:** `net = coder.ai.enableParameterUpdate(net);`
  The function returns the updated network; ignoring the output does nothing.
- **Load into a `persistent` variable** via `coder.loadDeepLearningNetwork` —
  not as an input argument, not `coder.load`, not an extrinsic call.
- **Include the weight-refresh branch.** The design file must actually assign new
  values into `net.Learnables.Value`, guarded by a flag (e.g. `doUpdate`) so a
  normal inference call skips the reload. Without this the network is *updatable*
  but never *updated*.
- Do **not** pass the learnables *table* as an entry-point input — the table's
  string columns are unsupported for codegen. Passing the **`Value` cell array**
  is supported and is the no-filesystem path (see
  [Pattern: Weights passed as an argument](#pattern-weights-passed-as-an-argument-no-filesystem-targets)).

### 2. Check layer compatibility

Only a specific set of layers supports runtime update. There is **no public API
to query updatability** — the reliable signal is the codegen diagnostic, which
names the offending layer.

- If every learnable layer is in the supported set (custom, `fullyConnectedLayer`,
  `lstmLayer`, `bilstmLayer`, `gruLayer`, `lstmProjectedLayer`,
  `gruProjectedLayer`), proceed to step 4.
- If the network contains other learnable layers (e.g. `convolution2dLayer`,
  `batchNormalizationLayer`), expect codegen to fail and go to step 3.
- A layer does **not** have to be learnable to block update. Pooling layers
  (`maxPooling2dLayer`, `averagePooling2dLayer`, `globalAveragePooling2dLayer`,
  and the 1-D variants), `additionLayer`, and `geluLayer` all inhibit parameter
  update despite having nothing to update. Do not assume a layer is harmless
  because it has no learnables, and do not generalize by category — the
  compatibility reference enumerates which members block and which do not. These
  are remediated the same way, with a custom layer. Go to step 3.
- Some blockers fail with a diagnostic that never mentions
  `enableParameterUpdate` and never names the layer. If codegen fails for a reason
  you cannot explain, re-run it without the `coder.ai.enableParameterUpdate` line:
  if it then succeeds, you have an update blocker regardless of what the message
  said.

See `references/updatable-layer-compatibility.md` for the full supported and
blocking layer lists and the codegen-error-driven detection procedure —
consult it when deciding whether a network is updatable as-is.

### 3. Remediate unsupported layers (if needed)

Replace **each** unsupported layer — whatever it is: convolution,
batch/layer/group normalization, transposed or grouped convolution, embedding —
with a **custom layer** (`nnet.layer.Layer` subclass) that has the same
learnables and equivalent forward math. Custom layers are always in the
supported set, so this makes the whole network updatable. The recipe is
layer-agnostic; only the learnables and the forward math change per layer.

A layer without learnables can still block update. For a non-learnable blocker
such as `additionLayer` or a pooling layer, write a custom layer with an **empty**
`properties (Learnable)` block that reproduces the operation in `predict`, then
swap it in with `replaceLayer`. A `functionLayer` is only an option when its
`PredictFcn` is a **named** function on the path: codegen rejects
`functionLayer(@(x) ...)` with *"functionLayer must specify a 'PredictFcn' that is
a named function on the path"*.

After the **last** `replaceLayer`, call `initialize(net, X)` — `replaceLayer`
resets `Initialized` to `false`, and calling `predict` or `codegen` on an
uninitialized network fails with *"Uninitialized dlnetwork object"*. Replacing
several layers in a row needs no `initialize` in between; one call after the
final replacement initializes them all.

One caveat that trips people up: **normalization layers carry state that is not
a learnable.** For `batchNormalizationLayer`, only `Scale` and `Offset` go in the
`properties (Learnable)` block — the running mean/variance (`TrainedMean`,
`TrainedVariance`) and `Epsilon` are inference-time constants and must stay
non-learnable.

See `references/updatable-custom-layer-remediation.md` for the step-by-step
walkthrough, the **per-layer recipe table** (learnables vs. state and forward
math for each common unsupported layer), the codegen gotchas, and the full
constraint list — consult it whenever a network has an unsupported learnable
layer. It contains the full `customConv2dLayer` template; use that as the
structural template and adapt its learnables and `predict` body to the layer you
are replacing.

### 4. Generate code (use the shared codegen steps)

Once the design file is ready and compatibility is confirmed, generate code with
the shared code-generation steps in `references/codegen-workflow.md` (MEX-first
generation, numeric verification host vs. MEX, then lib/exe/DLL). The
runtime-update design file plugs into those steps as the entry-point function.

Carry forward the `TargetLibrary="none"` requirement stated in
[When to use this workflow](#when-to-use-this-workflow). The practical consequence
at codegen time: if the user is on this runtime-update workflow and asks to switch to a
third-party library (e.g. "use cuDNN for speed"), do **not** silently comply —
explain that a library-based target cannot use runtime update at all
(codegen errors with *"…does not support online update of learnables. Consider
using target library 'none'."*) and updates weights instead through the separate
**restart-based** path, `coder.regenerateDeepLearningParameters` (see
`references/restart-based-parameter-update-workflow.md`). That path trades
in-place runtime update for a host-side rewrite of the generated `.bin`
parameter files plus a MEX `clear` or an exe restart.

### 5. Refresh the parameters after deployment

This is the half that actually changes the weights. New values are produced by
**retraining in MATLAB** (which yields a `dlnetwork` with different `Learnables`);
the steps below only move those values into the already-deployed code.

`net.Learnables.Value` is a **cell array of `dlarray`**, one cell per learnable
parameter, in the row order of the `net.Learnables` table. Whatever transport you
use must supply a cell array of that same shape and type.

The payload is **the remediated network's** `Learnables.Value`. Remediation
(step 3) is a code-generation transform, not a training step: the user retrains
the original network, then applies the same layer swaps to it that were applied
before codegen, and ships the result's learnables.

```matlab
netDeployed = remediateForCodegen(netRetrained);   % the same swaps as step 3
payload = netDeployed.Learnables.Value;            % hand to a transport below
```

Write step 3's swaps as a function of the network so this is a reuse rather than
a rewrite. If no layer needed remediation, `netRetrained.Learnables.Value` is
already the payload.

**Never assemble the payload positionally from a network with a different layer
set.** A custom layer's row order follows its `properties (Learnable)`
declaration order and need not match the layer it replaced, so a positional copy
can land a parameter in the wrong slot — and because the sizes match, nothing
errors; the deployed network just predicts badly. Re-applying the step-3
transform avoids this by construction, since the layout comes from the same
classdefs both times. Validated on R2026a: re-remediating the retrained network
reproduces the deployed row order exactly.

**Transport A — `.coderdata` file (targets with a filesystem).**
`coder.write` (R2023a+) serializes data to a `.coderdata` file; `coder.read` in
the design file loads it back in the generated code. To ship new weights, rewrite
the file — no regeneration, no recompilation, and the running process picks them
up on its next update call. Writing the `Learnables.Value` cell as-is, as below,
needs R2026a: `coder.write` and `coder.read` accept `dlarray` data only from
R2026a, and on R2025a and R2025b `coder.write` rejects the cell with
`Coder:toolbox:CoderReadBadTypeHeader`.

```matlab
% In MATLAB, after retraining: write the payload built above to a data file.
% netDeployed is the retrained network with the step-3 swaps re-applied.
% If no layer was remediated, netDeployed and netRetrained are interchangeable.
coder.write("learnables.coderdata", netDeployed.Learnables.Value);
```

```matlab
% In the design file (inside the doUpdate branch):
net.Learnables.Value = coder.read("learnables.coderdata");
```

The generated code opens that file by name at run time, so deploy it alongside
the executable and replace it in place to update the network. `coder.read` can
also return a status: `[data, errID] = coder.read(...)` yields a
`coder.ReadStatus` — check it if a missing or corrupt file must be handled
gracefully in the field rather than erroring.

> **The `.coderdata` file must exist before you run codegen.** `coder.read`
> inspects the file at **compile** time to infer its output type, so codegen fails
> with `Unable to open file 'learnables.coderdata'. This file determines the
> output type of a coder.read function call at compile-time.` if it is missing —
> even though the file's whole purpose is to be replaced later at run time. Run
> the `coder.write` call above *before* codegen, not just before deployment.

Either of two files satisfies codegen, and they must use **the same filename
`coder.read` opens**:

| Route | Call | Run-time behaviour |
|-------|------|--------------------|
| Placeholder payload (default) | `coder.write("learnables.coderdata", net.Learnables.Value)` | Works immediately — the deployed binary reads the placeholder weights until a retrained file replaces it |
| Type header only | `coder.write("learnables.coderdata", net.Learnables.Value, TypeHeaderOnly=true)` | Codegen succeeds, but the read **errors** until a real payload replaces the file: *"Unable to read the given .coderdata file because it contains only a type header and does not contain any data."* |

Prefer the placeholder payload unless you specifically want to ship no weights in
the data file: it costs almost nothing (a header-only file is barely smaller,
since the header still encodes the whole cell-of-`dlarray` structure) and the
deployed binary works before the first update lands. Writing the header to a
*different* filename does not help — codegen resolves the type from the exact
path named in the `coder.read` call.

**Transport B — entry-point argument (no-filesystem targets).**
Microcontrollers and similar bare-metal targets have no file system for
`coder.read`. Pass the learnables **into** the design file instead — as the
`Value` cell array (or as separate arguments) — and specify the type at codegen
time with `coder.typeof`:

```matlab
codegen -config cfg -args {in, true, coder.typeof(net.Learnables.Value)} predictUpdatableArgs
```

The caller supplies the new weights, so getting them onto the device (copying
into flash, receiving them over a link) is the application's responsibility. See
[Pattern: Weights passed as an argument](#pattern-weights-passed-as-an-argument-no-filesystem-targets).

**Write `dlarray`, not plain numerics.** Because the cells hold `dlarray`, the
values you write must be `dlarray` too. Writing `single`/`double` and reading it
back fails codegen with *"Unable to write a value of type single into a variable
of type dlarray. Code generation does not support changing types through
assignment."* Pass the `Learnables.Value` cell straight to `coder.write` rather
than calling `extractdata` on it first. `Learnables.Value` will not accept plain
numerics either — assigning a cell of `single` raises
*"each entry of `Value` must be a 1-by-1 cell array containing a dlarray
object"*, so the `dlarray` wrapper has to survive the whole round trip.

## Key Functions

| Function | Purpose | Toolbox | Available From |
|----------|---------|---------|----------------|
| `coder.ai.enableParameterUpdate` | Make a `dlnetwork`'s learnables updatable in generated code; **returns** the updated network | MATLAB Coder | R2025a |
| `coder.loadDeepLearningNetwork` | Load a network from a MAT file inside a codegen entry-point | MATLAB Coder | R2017b |
| `coder.write` | In MATLAB: serialize the new learnables to a `.coderdata` file | MATLAB Coder | R2023a (`dlarray` data: R2026a) |
| `coder.read` | In the design file: read a `.coderdata` file at run time in generated code | MATLAB Coder | R2023a (`dlarray` data: R2026a) |
| `predict` | Run inference on a `dlnetwork` | Deep Learning Toolbox | R2019b |
| `dlnetwork` | Deep learning network object | Deep Learning Toolbox | R2019b |

## Patterns

### Pattern: Runtime-update design file

Use as the codegen entry-point whenever the deployed network's weights must be
updatable at run time. The `persistent` guard loads the network once; every call
re-applies `enableParameterUpdate` (a no-op outside codegen) and runs inference.
The `doUpdate` branch is what actually installs new weights — pass `true` only on
the call where fresh parameters should be loaded.

```matlab
function out = predictUpdatable(in, doUpdate)
%#codegen
% predictUpdatable  Codegen entry-point (design file) whose network learnables
% can be updated at run time via coder.ai.enableParameterUpdate, without
% regenerating the generated C/C++ or CUDA code.
%
% Requirements for runtime parameter update:
%   - Load the network into a PERSISTENT variable (not an input argument).
%   - CAPTURE the return value of coder.ai.enableParameterUpdate.
%   - Generate code with TargetLibrary="none" (generic C/C++ or plain CUDA).
%   - Assign new values into net.Learnables.Value to actually update the weights.

persistent net
if isempty(net)
    net = coder.loadDeepLearningNetwork('myNet.mat'); % REPLACE: your network MAT file
end
net = coder.ai.enableParameterUpdate(net);            % returns the updatable network

if doUpdate
    % Learnables.Value is a cell array of dlarray - the data file must hold
    % dlarray values (write the Learnables.Value cell directly).
    net.Learnables.Value = coder.read('learnables.coderdata'); % REPLACE: your data file
end

dlIn = dlarray(in, 'SSCB'); % REPLACE: data format for your input (e.g. 'CBT' for sequences)
dlOut = predict(net, dlIn);
out = extractdata(dlOut);
end
```

Because `net` is `persistent`, weights installed on a `doUpdate` call stay in
effect for subsequent calls — you do not re-read the file every inference.

#### Variant: the entry-point input is already a `dlarray`

Both patterns above assume a **numeric** input, so they wrap it with
`dlarray(in, fmt)`. A `dlarray` is also a valid entry-point argument type — the
numeric shape above remains the recommended default — and if the caller supplies
a **formatted** one, drop the wrap and pass it straight to `predict`:

```matlab
function out = predictUpdatable(in, doUpdate)   % in :: formatted dlarray
%#codegen
persistent net
if isempty(net)
    net = coder.loadDeepLearningNetwork('myNet.mat'); % REPLACE: your network MAT file
end
net = coder.ai.enableParameterUpdate(net);

if doUpdate
    net.Learnables.Value = coder.read('learnables.coderdata'); % REPLACE: your data file
end

out = extractdata(predict(net, in));   % no dlarray() call - 'in' is already formatted
end
```

Declare the argument type from a representative formatted `dlarray`, because the
format labels are part of the type:

```matlab
x = dlarray(single(zeros(224,224,3,1)), 'SSCB'); % REPLACE: size, class, data format
codegen -config cfg -args {coder.typeof(x), true} predictUpdatable
```

Which input type needs the wrap:

| Entry-point argument type | `dlarray(in, fmt)` needed? | Why |
|---------------------------|----------------------------|-----|
| Numeric array | **Yes** | Through R2026a, `predict` requires a formatted `dlarray` in generated code |
| `coder.typeof(dlarray(x))` — unformatted | **Yes** | Through R2026a, codegen fails: `Input dlarray argument to 'predict' method must be a formatted dlarray.` |
| `coder.typeof(dlarray(x,'SSCB'))` — formatted | **No** | Already carries the format; pass it directly |

Note that an unformatted `dlarray` works with `predict` when you run the function
in MATLAB but, through R2026a, fails at codegen — so this is one of the cases where
a design file that behaves correctly in MATLAB still needs the wrap to generate
code. R2026b relaxes both rows, also with `coder.ai.enableParameterUpdate`, as long
as the input matches the network's input layout or `InputDataFormats` names it;
see `references/dlnetwork-codegen.md`.

Re-wrapping an already-formatted `dlarray` is **not** an error (`dlarray(in,'SSCB')`
on an `SSCB` input is accepted, and a permuted spec such as `'CBSS'` reorders the
dimensions), so leaving the line in a formatted-input design file is harmless — it
is simply redundant.

**Cost at the C interface.** A `dlarray` argument changes the generated function
signature, which matters for `lib`/`exe` targets that hand-written code must call:

```c
/* numeric input  */ void predictUpdatable(const float in[150528], boolean_T doUpdate, float out[1000]);
/* dlarray input  */ void predictUpdatable(const dlarray *in, boolean_T doUpdate, float out[1000]);
```

In the measured builds, for a fixed-size input the generated `dlarray` type is a
thin wrapper over the same buffer — the format labels are compile-time-only and
do not appear in the struct — so the caller just wraps its data:

```c
typedef struct {
  float Data[150528];
} dlarray;
```

Prefer the numeric-input form for `lib`/`exe` deployment unless the caller already
holds `dlarray` data, and note that a MEX built with a `dlarray` argument type
**rejects** a plain numeric call (`Incorrect class found: expected
'deep.internal.coder.dlarray'`).

### Pattern: Weights passed as an argument (no-filesystem targets)

On a microcontroller or other bare-metal target there is no file system for
`coder.read`. Pass the learnables in as an entry-point argument instead — the
same `Value` cell array — and let the application decide how they arrive (copied
into flash, received over a link, and so on).

```matlab
function out = predictUpdatableArgs(in, doUpdate, newLearnables)
%#codegen
% newLearnables: cell array of dlarray matching net.Learnables.Value
% (same order and sizes as the net.Learnables table rows).

persistent net
if isempty(net)
    net = coder.loadDeepLearningNetwork('myNet.mat'); % REPLACE: your network MAT file
end
net = coder.ai.enableParameterUpdate(net);

if doUpdate
    net.Learnables.Value = newLearnables;
end

dlIn = dlarray(in, 'SSCB'); % REPLACE: data format for your input
out = extractdata(predict(net, dlIn));
end
```

If `in` is already a formatted `dlarray`, drop the `dlarray(...)` line here too —
see the variant above.

Specify the argument type from a representative network at codegen time:

```matlab
codegen -config cfg -args {in, true, coder.typeof(net.Learnables.Value)} predictUpdatableArgs
```

Pass the **`Value` cell array**, never the `net.Learnables` *table* — the table's
string columns are unsupported for codegen.

### Pattern: Custom-layer replacement (any blocking layer)

When **any** layer blocks update, subclass `nnet.layer.Layer` with matching
learnables and forward math, then swap it into the network with `replaceLayer` and
call `initialize(net, X)` once every replacement is done. The essentials are the
same regardless of layer type:
`%#codegen` **inside** the classdef, learnables under a `properties (Learnable)`
block, layer *state* (e.g. batch-norm running statistics) kept as non-learnable
properties, and forward-pass output sizes derived from the arrays (e.g.
`size(Weights,4)`, `numel(Scale)`) so the output is fixed-size for codegen. For a
non-learnable blocker the `properties (Learnable)` block is simply empty.

The full `customConv2dLayer` template — a stride-1, undilated, zero-padded "same"
2-D convolution validated end-to-end on R2026a (passes codegen with
`TargetLibrary="none"`; the generated C++ stores `Weights`/`Bias` as mutable
fields), and correct unchanged only for a `convolution2dLayer` with those settings
— lives in `references/updatable-custom-layer-remediation.md`, alongside the exact
conditions, the check against the original network, the per-layer recipe table
and the steps to adapt it to any other unsupported layer. Consult that reference
whenever a network contains an unsupported learnable layer.

## Conventions

- **Always** capture the return of `coder.ai.enableParameterUpdate` — it does not
  mutate in place.
- **Always** load the network into a `persistent` variable with
  `coder.loadDeepLearningNetwork` inside the entry-point.
- **Only** `TargetLibrary="none"` supports runtime parameter update (stated in full
  under [When to use this workflow](#when-to-use-this-workflow)) — do not switch to
  a third-party DL library on this workflow.
- **Always** assign into `net.Learnables.Value` somewhere in the design file —
  enabling update without a refresh branch leaves the weights frozen.
- **Always** write learnables as `dlarray` (pass `net.Learnables.Value` straight to
  `coder.write`); a plain `single`/`double` payload fails codegen on type mismatch.
- **Learnables compression must be `none`.** Runtime update is incompatible with
  compressed/mixed-precision learnables, in addition to the `TargetLibrary`
  restriction.
- **Prefer** replacing an unsupported layer with a custom layer over abandoning
  runtime update; custom layers are always updatable.
- **Keep** the native-`dlnetwork` design file when generating code; do not
  substitute the PyTorch entry-point pattern.
- Input-layer normalization parameters are **not** learnables and are not updated.

## Common Mistakes

| Mistake | Why It's Wrong | Correct Approach |
|---------|---------------|-----------------|
| Using `coder.regenerateDeepLearningParameters` for **runtime**, library-free update | That is the **restart-based** path for **library-based** targets; against a `none` build it errors with `UnsupportedTargetLibForUpdate` | For runtime update on `TargetLibrary="none"`, use `coder.ai.enableParameterUpdate` in the design file. For the restart-based path, see `references/restart-based-parameter-update-workflow.md` |
| `coder.ai.enableParameterUpdate(net);` (output discarded) | Returns the updated network; discarding it is a no-op | `net = coder.ai.enableParameterUpdate(net);` |
| Setting a third-party `TargetLibrary` (cuDNN/TensorRT/mkldnn) | Runtime update is unsupported there | Use `TargetLibrary="none"` (generic C/C++ or plain CUDA) |
| Passing the learnables **table** as an entry-point input | The table's string columns are unsupported for codegen | Pass the `Value` **cell array** instead, or read it with `coder.read` |
| Calling `enableParameterUpdate` but never assigning `net.Learnables.Value` | The network is updatable but nothing ever updates it — weights stay frozen | Add a `doUpdate`-guarded `net.Learnables.Value = ...` branch |
| `coder.write`-ing `extractdata(...)` / plain `single` learnables | `Learnables.Value` cells hold `dlarray`; codegen rejects the type change on assignment | Write the `Learnables.Value` cell directly (keeps `dlarray`) |
| Shipping `netRetrained.Learnables.Value` after remediating a layer | The remediated network's learnable set can differ from the training network's — rows may be ordered differently | Re-apply the step-3 swaps to the retrained network, then ship that network's `Learnables.Value` |
| Expecting `coder.read` to work on a microcontroller | Bare-metal targets have no file system for the runtime file read | Pass learnables in as an entry-point argument instead |
| Custom layer without `%#codegen` | Codegen rejects custom layers lacking the directive | Put `%#codegen` on the line after `classdef` |
| Forward-pass output sized from object properties | Output dimension isn't fixed-size → codegen error | Derive sizes from the learnable arrays, e.g. `size(Weights,4)` |
| Trying to query updatability with a function/property | There is no public API for it; guessing invents a nonexistent call | Use the supported-layer list + the codegen diagnostic (which names the blocking layer) |
| Putting batch-norm running mean/variance in `properties (Learnable)` | They are inference-time state, not learnables; codegen then tries to update them | Only `Scale`/`Offset` are learnable; keep `TrainedMean`/`TrainedVariance`/`Epsilon` as non-learnable constants |
| Assembling the payload positionally from a network with a different layer set | Row order can differ between the retrained and remediated networks; sizes still match, so nothing errors and the network silently predicts badly | Build the payload from a network the step-3 swaps were applied to, so the layout comes from the same custom-layer classdefs |
| Renaming parameters in the custom layer (`A`/`B`, `Mean`/`Var`) | The values no longer come straight from the retrained network, so every update needs layer-specific conversion arithmetic | Keep the original layer's parameter names so the remediation swap copies values across unchanged |
| Assuming remediation only applies to convolution layers | Any unsupported learnable layer can be replaced the same way | Apply the custom-layer recipe to whatever the diagnostic names (batchnorm, layernorm, embedding, self-attention, …) |
| `functionLayer(@(x) ...)` for a non-learnable blocker | Codegen rejects an anonymous `PredictFcn`; it must be a named function on the path | Write a full custom `classdef` with `%#codegen`, or point `PredictFcn` at a named function |
| Assuming pooling and other non-learnable layers are harmless | `maxPooling2dLayer`, `averagePooling2dLayer`, `globalAveragePooling2dLayer`, the 1-D pooling variants, and `geluLayer` all block update | Check the enumerated blocker list in `updatable-layer-compatibility.md`; remediate each blocker with a custom layer |
| Not calling `coder.write` before codegen | `coder.read` reads the file at **compile** time to infer its output type, so the file must already exist | `coder.write` the learnables before running codegen, even though the file is replaced at run time |
| Writing the compile-time `.coderdata` file under a *different* name than `coder.read` opens | Codegen resolves the type from the exact path in the `coder.read` call, so it still fails with "Unable to open file" | Write to the same filename; use `TypeHeaderOnly=true` if you do not want to ship placeholder weights |
| Skipping `initialize` after `replaceLayer` | `replaceLayer` resets `Initialized` to `false`, so `predict`/`codegen` fails with "Uninitialized dlnetwork object" | Call `initialize(net, X)` after the last `replaceLayer`, before `predict`, `codegen`, or `save` |
| Passing an **unformatted** `dlarray` to `predict` in a design file | It runs in MATLAB but codegen through R2026a fails with `Input dlarray argument to 'predict' method must be a formatted dlarray.` | Wrap it — `dlarray(in, 'SSCB')` — or declare the argument as a *formatted* `dlarray` with `coder.typeof(dlarray(x,'SSCB'))` |
| Remediating a layer that `TargetLibrary="none"` simply does not support | `networkLayer` and anonymous `functionLayer` fail with or without `enableParameterUpdate` — a custom layer cannot fix a target limitation | Re-run codegen without `enableParameterUpdate` to tell the two apart; use `expandLayers` for `networkLayer` |

## Related references

- `references/updatable-layer-compatibility.md` — Supported vs. unsupported layer
  table and the codegen-error-driven detection procedure (the diagnostic names the
  layer; it is not in `ME.message`). Consult when deciding whether a network is
  updatable as-is or which layer is blocking codegen.
- `references/updatable-custom-layer-remediation.md` — Step-by-step custom-layer
  authoring to replace an unsupported layer, the specific codegen gotchas, and the
  full constraint list. Consult whenever a network contains an unsupported learnable
  layer.
- `references/restart-based-parameter-update-workflow.md` — The **restart-based**
  (post-code-generation) update path for **library-based** targets via
  `coder.regenerateDeepLearningParameters`. Consult when the build uses a
  library-based target rather than `TargetLibrary="none"`.
- `references/codegen-workflow.md` — Shared MEX/verify/lib code-generation steps
  the runtime-update design file plugs into.

----

Copyright 2026 The MathWorks, Inc.

----

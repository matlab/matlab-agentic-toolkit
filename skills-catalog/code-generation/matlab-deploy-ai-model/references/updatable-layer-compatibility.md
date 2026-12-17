# Layer Compatibility for Runtime Parameter Update

## Supported layers

Only these layers emit updatable-parameter code under
`coder.ai.enableParameterUpdate`:

| Layer | Notes |
|-------|-------|
| Custom layers (`nnet.layer.Layer` subclass) | Always supported — the remediation path for anything else |
| `fullyConnectedLayer` | |
| `lstmLayer` | |
| `bilstmLayer` | |
| `gruLayer` | |
| `lstmProjectedLayer` | |
| `gruProjectedLayer` | |

## How the gate behaves

`enableParameterUpdate` checks that list **per layer**, whether or not the layer
— or the network — holds any learnables. Two consequences:

- **There are no silent partial updates.** A layer that carries learnables and is
  not in the supported set always fails codegen; it never generates code that
  quietly skips refreshing its weights. So when a build succeeds under
  `enableParameterUpdate`, every learnable in it is refreshable.
- **Layers with nothing to update are rejected too**, and which ones is not
  predictable from anything you can reason about. `additionLayer` is rejected
  while `multiplicationLayer` in an otherwise identical graph is accepted, and
  `globalAveragePooling2dLayer` is rejected while `globalMaxPooling2dLayer` is
  accepted.

So treat the lists below as enumerations, never as rules, and never generalize
from one member of a layer family to another.

## Layers that block update — every one of these fails codegen

Every layer listed below blocks. Most fail with this diagnostic, which **names
the offending layer**:

```
Code generation does not support using coder.ai.enableParameterUpdate for layer 'conv'.
```

Some fail without naming the layer at all — see *Blockers that do not name
themselves* below before concluding an unexplained codegen error is unrelated.

Carrying learnables makes no difference to *whether* a layer blocks —
`convolution2dLayer` and `additionLayer` fail identically. It changes only what
the replacement has to look like.

### Carry learnables — replace, and carry the weights across

- `convolution2dLayer`, `convolution1dLayer`, `transposedConv2dLayer`
- `groupedConvolution2dLayer`
- `batchNormalizationLayer`
- `groupNormalizationLayer`, `layerNormalizationLayer`
- `embeddingLayer`
- `selfAttentionLayer`, `positionEmbeddingLayer`,
  `embeddingConcatenationLayer` — the attention/transformer family blocks update
  like any other unsupported learnable layer

### Carry no learnables — replace only to unblock the build

- `additionLayer`
- `maxPooling2dLayer`, `averagePooling2dLayer`, `globalAveragePooling2dLayer`
- `maxPooling1dLayer`, `averagePooling1dLayer`
- `geluLayer`
- `spaceToDepthLayer`, `depthToSpace2dLayer`, `resize2dLayer`
- `indexing1dLayer`

There is nothing to make updatable in these, but they must still be replaced for
the network to build. Reproduce the operation in a **custom layer**
(`nnet.layer.Layer` subclass with `%#codegen`, an empty `properties (Learnable)`
block, and the operation in `predict`) and swap it in with `replaceLayer`. A
`functionLayer` works **only** if its `PredictFcn` is a named function on the
path — codegen rejects an anonymous `PredictFcn` outright, so
`functionLayer(@(x) ...)` is not a shortcut here. See
`updatable-custom-layer-remediation.md`.

## Confirmed non-blocking

These build fine under `enableParameterUpdate`. They are not
"supported for update"; they hold nothing to update and simply do not get in the
way:

- `globalMaxPooling2dLayer`, `globalAveragePooling1dLayer`,
  `globalMaxPooling1dLayer`
- `multiplicationLayer`, `depthConcatenationLayer`, `concatenationLayer`
- `reluLayer`, `leakyReluLayer`, `clippedReluLayer`, `eluLayer`, `swishLayer`,
  `tanhLayer`, `sigmoidLayer`
- `softmaxLayer`, `dropoutLayer`, `flattenLayer`, `crossChannelNormalizationLayer`
- `functionLayer` whose `PredictFcn` is a **named** function

**A layer absent from both lists is unknown, not safe.** Run the two-arm check
below instead of reasoning from a neighbour: `maxPooling2dLayer` blocks while
`globalMaxPooling2dLayer` does not, and `additionLayer` blocks while
`multiplicationLayer` does not.

## Blockers that do not name themselves

Most blockers emit the diagnostic above. Some do not: codegen instead fails
downstream with a generic constant-folding or fixed-size complaint that mentions
neither the layer nor parameter update, even though removing
`enableParameterUpdate` makes the same network build. It is the same rejection
either way, so treat an unexplained codegen failure as a possible blocker until
the discriminator below rules it out.

Two consequences:

- **Do not read such a message literally.** A size- or constant-related codegen
  error is not evidence that the network is free of update blockers.
- **Do not rewrite a working custom layer.** These messages overlap with the
  symptom of a real authoring mistake — a custom layer sizing its output from
  object properties instead of from its learnable arrays (see the gotchas table
  in `updatable-custom-layer-remediation.md`). If your `predict` already derives
  sizes from its learnables, suspect a blocker instead.

**The discriminator:** re-run the same codegen with the
`coder.ai.enableParameterUpdate` line removed. If it now succeeds the failure is
an update blocker — find which layer by checking the network against the blocking
lists above — and if it still fails the problem is genuinely elsewhere.

## Layers unsupported by `TargetLibrary="none"` itself

Runtime update requires `TargetLibrary="none"`, and that target supports **fewer
layers** than the third-party libraries (cuDNN/TensorRT/mkldnn). These fail codegen
with **or without** `enableParameterUpdate`, so they are **not** update blockers.
The fix is whatever makes the layer generate code at all, which is not always a
custom layer — check the table before assuming:

| Layer | Diagnostic | What to do |
|-------|-----------|------------|
| `networkLayer` (nested `dlnetwork`) | `Code generation for network layers including 'NAME' is not supported. First expand the network using 'expandLayers'.` | Call `expandLayers(net)` to flatten the nesting before codegen |
| `functionLayer` with an anonymous `PredictFcn` | `The functionLayer 'NAME' specifies an anonymous function for 'PredictFcn'. For code generation, functionLayer must specify a 'PredictFcn' that is a named function on the path.` | Point `PredictFcn` at a named function on the path, or write a full custom `classdef` |

Distinguish these from update blockers before reaching for remediation — the
two-arm check in the previous section tells you which kind you have. An update
blocker is remediated by swapping in a custom layer so its learnables stay
refreshable; a target limitation is not, and a custom layer is usually the wrong
tool for it. Use the fix in the table instead.

## Codegen-error-driven detection

There is no public API to query updatability programmatically — do not invent
one. Use the supported-layer list above, and confirm by codegen when unsure.

When you are unsure whether a network is updatable, run codegen on the design
file and read the diagnostic. On a blocking layer, codegen usually fails with the
layer-naming message shown above.

Key point: the layer name appears in the **codegen diagnostic text**, not in
`ME.message`. If you catch the error programmatically, `ME.identifier` is the
generic `emlc:compilationError` and `ME.message` does not contain the layer name
— inspect the full diagnostic report (the printed codegen output) instead.

Detection loop:

1. Build the design file (via the shared codegen steps in
   `references/codegen-workflow.md`, or a quick
   `codegen ... -config coder.config('mex')` for a fast check).
2. If it succeeds, the network is fully updatable — done.
3. If it fails, read the diagnostic:
   - `...for layer 'NAME'` — that layer is an update blocker. Go to step 5.
   - **Any error that does not name a layer** — do **not** assume the network is
     fine, and do not assume the message means what it says. Go to step 4.
4. Re-run the same codegen with the `coder.ai.enableParameterUpdate` line
   removed:
   - Now succeeds → the failure *is* an update blocker whose diagnostic does not
     say so. Identify it by checking the network's layers against the blocking
     lists above, then go to step 5.
   - Still fails → not an update problem. Either the layer is unsupported by
     `TargetLibrary="none"` (see the table above) or the design file has an
     ordinary codegen bug. Fix that first; remediation will not help.
5. Remediate that layer (see `updatable-custom-layer-remediation.md`), then
   repeat from step 1 until codegen succeeds.

Codegen names **one** blocking layer at a time, so expect to run this loop once
per blocking layer rather than getting a complete list up front.

> **Scope of the layer classifications above.** The blocking / non-blocking lists
> were established with `coder.config('mex')` and `TargetLibrary="none"`. Treat
> them as a starting point, not a guarantee for other releases or target types:
> when a layer is not listed, run the two-arm check in step 4 rather than
> assuming it is safe.

----

Copyright 2026 The MathWorks, Inc.

----

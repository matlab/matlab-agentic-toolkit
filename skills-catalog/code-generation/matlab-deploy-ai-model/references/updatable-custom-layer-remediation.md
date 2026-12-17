# Custom-Layer Remediation for Unsupported Layers

When a network contains **any** layer that blocks runtime update (see
`updatable-layer-compatibility.md`), replace it with a custom layer that has the
same learnables and forward math. Custom layers are always in the supported set,
so the whole network becomes updatable. This applies to every blocking layer —
convolution, batch/layer normalization, embedding, self-attention, and so on —
not just convolution.

It also applies to blocking layers that have **no learnables at all** (pooling,
`additionLayer`, `geluLayer`, and the others enumerated in
`updatable-layer-compatibility.md`). Remediate those the same way: a custom layer
with an **empty** `properties (Learnable)` block and the operation reproduced in
`predict`. A `functionLayer` also works, but only if its `PredictFcn` is a
**named** function on the path — codegen rejects an anonymous `PredictFcn`.

Before remediating, make sure you actually have an update blocker and not a
`TargetLibrary="none"` limitation: re-run the same codegen without the
`coder.ai.enableParameterUpdate` line. If it still fails, remediation will not
help — see the target-limitation table in `updatable-layer-compatibility.md`.

The `customConv2dLayer` template in
[Worked example: replacing a 2-D convolution](#worked-example-replacing-a-2-d-convolution)
below is one worked example; the recipe that follows is the general pattern to
adapt for whichever layer the diagnostic names.

## Steps (any layer)

1. **Identify the blocking layer** from the codegen diagnostic
   (`...for layer 'NAME'`). If the diagnostic says something else entirely, some
   blockers are reported without ever naming the layer — run the two-arm check in
   `updatable-layer-compatibility.md` and identify the layer from the blocking
   lists there.
2. **List the original layer's learnables vs. its state.** Only learnables
   become updatable properties; state (e.g. batch-norm running statistics) stays
   as fixed constants, not learnables (see the per-layer recipes below).
   **Keep the original layer's parameter names**, so the deployed network can be
   built from a retrained one with no per-layer conversion code.
3. **Author a custom layer** subclassing `nnet.layer.Layer` with those same
   learnables and equivalent forward math. Use the `customConv2dLayer` template
   in the [worked example](#worked-example-replacing-a-2-d-convolution) below as
   a structural template regardless of the target layer — the skeleton
   (`%#codegen`, `properties (Learnable)`, fixed-size forward) is identical; only
   the learnables and the math change.
4. **Copy the trained parameters** from the original layer into the custom
   layer's properties (learnables *and* any state constants), so numerics are
   preserved.
5. **Swap the layer into the network** with `replaceLayer` — the `dlnetwork`
   object method, which takes and returns a `dlnetwork`; this is not the
   `layerGraph` API:

   ```matlab
   netOrig = net;   % keep the original for the check in step 6
   newLayer = customConv2dLayer(filterSize, numChannels, numFilters, "conv");
   newLayer.Weights = oldLayer.Weights;   % step 4 — same property names
   newLayer.Bias    = oldLayer.Bias;
   net = replaceLayer(net, "conv", newLayer);
   net = initialize(net, X);   % once, after the last replaceLayer
   ```

   `replaceLayer` resets the network's `Initialized` property to `false`, so
   **call `initialize(net, X)`** after the **last** `replaceLayer` and before
   `predict`, `codegen`, or `save`; calling `predict` or `codegen` on an
   uninitialized network fails with `Uninitialized dlnetwork object`. Replacing
   several layers in a row needs no `initialize` in between — one call after the
   final replacement initializes them all, and it preserves the parameters copied
   in step 4.
6. **Check the remediated network against the original**, not against itself,
   before you save it. Compare each replaced layer's output as well as the
   network output: a wrong replacement still generates code and accepts weight
   updates, and a pooling or softmax head can hide the difference at the output.
   Use random input, not the all-zero example often passed to `initialize`: on
   zeros, a dilation, a padding-split mismatch, or a `PaddingValue` that copies
   the input (`"replicate"` or a `"symmetric-…"` mode) gives identical outputs.

   ```matlab
   % netOrig: the network before step 5; net: after the last replaceLayer + initialize.
   Xc = dlarray(randn(size(X), "single"), dims(X));   % random data: an all-zero X can hide padding and dilation errors
   names = ["conv" string(netOrig.OutputNames)];   % REPLACE: every replaced layer's name
   yRef = cell(1, numel(names)); yNew = cell(1, numel(names));
   [yRef{:}] = predict(netOrig, Xc, Outputs=names);
   [yNew{:}] = predict(net,     Xc, Outputs=names);
   for k = 1:numel(names)
       assert(isequal(size(yNew{k}), size(yRef{k})), "%s: output size %s, original %s", ...
           names(k), mat2str(size(yNew{k})), mat2str(size(yRef{k})));
       err = max(abs(extractdata(yNew{k}) - extractdata(yRef{k})), [], "all");
       assert(err <= 1e-4*max(1, max(abs(extractdata(yRef{k})), [], "all")), ...
           "%s: max abs diff %g from the original network", names(k), err);
   end
   ```

   The bound is relative to the largest original output; if the task states its
   own tolerance, use that. Once the check passes, save the updated network to
   the MAT file the design file loads.
7. **Re-run codegen.** If another layer is now named in the diagnostic, repeat.

## Per-layer remediation recipes

Each row is a common unsupported learnable layer, the learnables to declare in
`properties (Learnable)`, anything that must stay **state/constant** (not a
learnable), and the forward math to reproduce. The classdef skeleton is the same
in every case; adapt from the `customConv2dLayer` template in the
[worked example](#worked-example-replacing-a-2-d-convolution) below.

| Original layer | Learnables (updatable) | State / constants (NOT learnable) | Forward math |
|----------------|------------------------|-----------------------------------|--------------|
| `convolution2dLayer`, `convolution1dLayer` | `Weights`, `Bias` | Stride, padding, dilation (fixed args): any of them that sets the output size must be a literal or a `properties (Constant)` value | Sliding-window convolution; output channels = `size(Weights,4)` (2-D) |
| `transposedConv2dLayer` | `Weights`, `Bias` | Stride, cropping | Transposed convolution |
| `groupedConvolution2dLayer` | `Weights`, `Bias` | Groups, stride, padding | Per-group convolution |
| `batchNormalizationLayer` | `Scale` (gamma), `Offset` (beta) | `TrainedMean`, `TrainedVariance`, `Epsilon` — inference-time constants | `(x - TrainedMean)./sqrt(TrainedVariance+Epsilon).*Scale + Offset`, per channel. Use the **stored running** statistics — do **not** compute mean/variance from the input |
| `layerNormalizationLayer` | `Scale`, `Offset` | `Epsilon`, normalized dims | Normalize over `[1 2 3]` (H,W,C): `mu = mean(X,[1 2 3])`, `v = mean((X-mu).^2,[1 2 3])`, then `(X-mu)./sqrt(v+Epsilon).*Scale + Offset` |
| `groupNormalizationLayer` | `Scale`, `Offset` | `Epsilon`, group count | Reshape to `[H W C/G G B]`, normalize per group over `[1 2 3]` with `mu`/`v` as above, reshape back, then scale/shift |
| `embeddingLayer` | `Weights` (embedding table) | Table dimensions | Gather rows of `Weights` by integer index |
| `selfAttentionLayer` | `QueryWeights`, `KeyWeights`, `ValueWeights`, `OutputWeights` (+ biases) | Head count, key/value channels | Scaled dot-product attention per head, then the output projection |

Key rule the conv case does not show on its own: **normalization layers carry
running statistics that are *not* learnables.** For `batchNormalizationLayer`,
put only `Scale` and `Offset` in `properties (Learnable)`; keep `TrainedMean`,
`TrainedVariance`, and `Epsilon` as ordinary (non-learnable) properties or baked
constants. Putting state in the learnable block makes codegen try to update it,
which is wrong and can fail.

## Codegen gotchas (each caused a failed attempt in testing)

| Gotcha | Symptom | Fix |
|--------|---------|-----|
| Missing `%#codegen` in the class | "custom layers without '%#codegen'..." | Put `%#codegen` on the line immediately after `classdef` |
| Output size read from object properties | "dimension N of output ... should be fixed-size" | Derive sizes from the learnable arrays: `size(Weights,4)`, not `layer.NumFilters`. For a layer with **no** learnables, size from a literal or a `properties (Constant)` value instead; an ordinary property value, even a precomputed one, is not a compile-time constant under `enableParameterUpdate` and fails the same way. **If your `predict` already does this**, the message is probably not about your custom layer at all — an update blocker elsewhere in the network can report itself this way. Run the two-arm check in `updatable-layer-compatibility.md` before rewriting `predict` |
| `enableParameterUpdate` return discarded | Weights are not updatable; no error, silent no-op | `net = coder.ai.enableParameterUpdate(net);` |
| Learnables table passed as entry-point input | Codegen error on unsupported string columns | Update via the `persistent` net, not a table argument |
| Custom layer renames the original layer's parameters | The retrained values no longer copy straight across, so every update needs hand-written per-layer conversion | Reuse the original parameter names exactly |
| `size(X)` to read all four dimensions | "Index exceeds array elements" when the batch size is 1 — `size` drops trailing singleton dimensions | Query each dimension individually: `size(X,1)`, `size(X,2)`, `size(X,3)`, `size(X,4)` |
| `functionLayer` with an anonymous `PredictFcn` | "functionLayer must specify a 'PredictFcn' that is a named function on the path" | Point `PredictFcn` at a named function on the path, or write a full custom `classdef` with `%#codegen` |
| `coder.read` with no `.coderdata` file present at codegen time | `Unable to open file 'NAME.coderdata'. This file determines the output type of a coder.read function call at compile-time.` | Run `coder.write` before codegen, even though the file will be replaced at run time — see the two routes below |
| `replaceLayer` followed straight by `predict` or `codegen` | "Uninitialized dlnetwork object" — `replaceLayer` resets `Initialized` to `false` | Call `initialize(net, X)` after the **last** `replaceLayer`, before `predict`, `codegen`, or `save` |
| Assuming a `TargetLibrary="none"` limitation is an update blocker | The layer is unsupported by the target, not by parameter update, and the remedy is often not a custom layer at all | Check whether the same codegen fails *without* `enableParameterUpdate`; if so see the target-limitation table in `updatable-layer-compatibility.md` — `expandLayers` for `networkLayer`, a named `PredictFcn` for anonymous `functionLayer` |
| Custom-layer `predict` returns a **formatted** `dlarray` | `initialize` fails: "Layer output has incorrect type for 'predict' ... Expected an unformatted dlarray, but instead was formatted" | A layer that does not subclass `nnet.layer.Formattable` receives and must return unformatted data — do not re-apply a data format in `predict` |

## Design constraints (all must hold)

- **`TargetLibrary="none"`** only — generic C/C++ or plain CUDA. This is the
  only target that supports **runtime** parameter update (the
  `coder.ai.enableParameterUpdate` path). Third-party deep-learning libraries —
  cuDNN and TensorRT (GPU), mkldnn (CPU) — do **not** support
  runtime update; a library-based target updates weights through the separate
  **restart-based** path (`coder.regenerateDeepLearningParameters`), which this
  reference does not cover. For this runtime-update custom-layer remediation
  workflow, keep `TargetLibrary="none"` and do not switch to a third-party
  library.
- **Learnables compression must be `none`** — runtime parameter update is
  incompatible with compressed or mixed-precision learnables.
- Load the network into a **`persistent`** variable via
  `coder.loadDeepLearningNetwork` inside the entry-point — not as an input
  argument, not `coder.load`, not an extrinsic call.
- **No nested networks** (a `dlnetwork` inside a custom layer's properties, or a
  `networkLayer` wrapping one). A `networkLayer` fails with *"Code generation for
  network layers including 'NAME' is not supported. First expand the network
  using 'expandLayers'."* — call `expandLayers(net)` to flatten the nesting
  before codegen. This is a `TargetLibrary="none"` limitation, not an update
  blocker, so custom-layer remediation does not help.
- **Input-layer normalization parameters are not learnables** — they cannot be
  updated at run time; bake them in or handle normalization explicitly.
- Keep learnable arrays **fixed-size**; the forward pass must produce
  fixed-size outputs derived from those arrays.

## Worked example: replacing a 2-D convolution

The `customConv2dLayer` below is a stride-1, undilated, zero-padded "same"
2-D convolution implemented as a custom layer, validated end-to-end on R2026a: it
passes codegen with `TargetLibrary="none"` and the generated C++ stores its
`Weights` and `Bias` as mutable fields. Use it unchanged **only** for a
`convolution2dLayer` on 2-D image (`"SSCB"`) input whose `Stride` and
`DilationFactor` are `[1 1]`, whose `PaddingValue` is `0`, and whose padding is
what `Padding="same"` gives at stride 1:
`[floor((fh-1)/2) ceil((fh-1)/2) floor((fw-1)/2) ceil((fw-1)/2)]` for an
`fh`-by-`fw` filter, odd, even or non-square. The default `Padding` is `0`,
which qualifies only for a 1-by-1 filter.

For any other `convolution2dLayer` the template computes a different
convolution, unless every setting that differs has nothing to act on — a
`PaddingValue` with no padding, or a dilation along a filter dimension of length
1 (a 1-by-1 filter has both) — and the assert below still rejects those. A stride, a different total padding, or a dilation without
compensating padding changes the output size. That errors only where a later
layer cannot take the new size (a fully connected layer, or an addition layer
whose other input keeps the original size) and otherwise passes silently, for
example through a global-pooling layer or a fully convolutional head. A dilation
with "same" padding, a non-zero `PaddingValue`, or a different split of the same
total padding keeps the size and changes the values, and nothing reports it: not
`initialize`, not codegen, and not a MEX check against the remediated network.

Assert the conditions before the swap in step 5, and run the check in
[step 6](#steps-any-layer) after it. The assert does not see the input format.
On sequence or other non-`"SSCB"` data the swap usually fails `initialize` in
step 5 with `Invalid network.`; where the sizes happen to fit it runs, and only
the step-6 check shows whether its output is right.

```matlab
fs = oldLayer.FilterSize;
samePad = [floor((fs(1)-1)/2) ceil((fs(1)-1)/2) floor((fs(2)-1)/2) ceil((fs(2)-1)/2)];
assert(isa(oldLayer, "nnet.cnn.layer.Convolution2DLayer") && ...
    isequal(oldLayer.Stride, [1 1]) && isequal(oldLayer.DilationFactor, [1 1]) && ...
    isequal(oldLayer.PaddingValue, 0) && ...
    (oldLayer.PaddingMode == "same" || isequal(oldLayer.PaddingSize, samePad)), ...
    "customConv2dLayer does not reproduce layer '%s'", oldLayer.Name);
```

For a convolution that fails the assert, or for **any other unsupported layer**,
use the template as the structural model: the skeleton (`%#codegen`,
`properties (Learnable)`, fixed-size forward) transfers unchanged; only the
`properties (Learnable)` entries and the `predict` math differ. Do not compute the
output size from stride, dilation or padding held in ordinary properties: under
`coder.ai.enableParameterUpdate` their values are not compile-time constants, and
codegen fails with *"For code generation dimension N of output M of layer NAME
should be fixed-size."* Write them as literals in `predict` or as
`properties (Constant)` instead. On R2026b this message appears only in the code
generation report.

```matlab
classdef customConv2dLayer < nnet.layer.Layer
    %#codegen
    % customConv2dLayer  A same-padding 2-D convolution implemented as a custom
    % layer so its learnables support runtime parameter update
    % (coder.ai.enableParameterUpdate) with library-free (TargetLibrary "none")
    % C/C++ code generation.
    % Reproduces convolution2dLayer only on SSCB input with Stride [1 1],
    % DilationFactor [1 1], PaddingValue 0 and "same" padding; check the
    % result against the original network.
    %
    % Use this as a template for replacing an unsupported learnable layer:
    %   1. Declare the layer's learnables under properties (Learnable).
    %   2. Initialize them if empty.
    %   3. Write predict so output sizes come from the learnable arrays
    %      (e.g. size(Weights,4)), keeping the output fixed-size for codegen.
    % After building the layer, copy the trained weights from the original layer
    % into Weights/Bias and swap it in with replaceLayer.

    properties
        FilterSize   % [fh fw]
        NumChannels  % input channels
        NumFilters   % output channels
    end

    properties (Learnable)
        Weights   % fh x fw x numChannels x numFilters
        Bias      % 1 x 1 x numFilters
    end

    methods
        function layer = customConv2dLayer(filterSize, numChannels, numFilters, name)
            layer.Name = name;
            layer.Description = "Custom same-padding 2-D convolution";
            layer.FilterSize = filterSize;
            layer.NumChannels = numChannels;
            layer.NumFilters = numFilters;
            layer.Weights = [];
            layer.Bias = [];
        end

        function layer = initialize(layer, ~)
            fh = layer.FilterSize(1);
            fw = layer.FilterSize(2);
            c = layer.NumChannels;
            f = layer.NumFilters;
            if isempty(layer.Weights)
                sc = sqrt(2/(fh*fw*c));
                layer.Weights = sc*randn(fh,fw,c,f,'single');
            end
            if isempty(layer.Bias)
                layer.Bias = zeros(1,1,f,'single');
            end
        end

        function Z = predict(layer, X)
            % X is SSCB: [H W C B]
            w = layer.Weights;               % fh x fw x C x F
            b = layer.Bias;                  % 1 x 1 x F
            % Derive sizes from the fixed-size learnable arrays so that the
            % output channel dimension is fixed-size for code generation.
            fh = size(w,1);
            fw = size(w,2);
            c  = size(w,3);
            f  = size(w,4);
            padTop = floor((fh-1)/2);
            padBottom = fh-1-padTop;
            padLeft = floor((fw-1)/2);
            padRight = fw-1-padLeft;

            h = size(X,1);
            wid = size(X,2);
            n = size(X,4);

            % Zero-pad spatially
            Xp = zeros(h+padTop+padBottom, wid+padLeft+padRight, c, n, 'like', X);
            Xp(padTop+1:padTop+h, padLeft+1:padLeft+wid, :, :) = X;

            Z = zeros(h, wid, f, n, 'like', X);
            for nn = 1:n
                for ff = 1:f
                    acc = zeros(h, wid, 'like', X);
                    for cc = 1:c
                        for i = 1:fh
                            for j = 1:fw
                                patch = Xp(i:i+h-1, j:j+wid-1, cc, nn);
                                acc = acc + patch .* w(i,j,cc,ff);
                            end
                        end
                    end
                    Z(:,:,ff,nn) = acc + b(1,1,ff);
                end
            end
        end
    end
end
```

> **Performance caveat.** The explicit-loop `predict` above is written for
> **clarity and codegen-correctness**, not speed — it prioritizes fixed-size,
> library-free-friendly code over throughput. The naive loop nest is slow
> relative to the built-in `convolution2dLayer` it replaces. It is a correct
> reference you can adapt; for performance-sensitive deployments, vectorize the
> forward pass and re-verify numerics after any change.

To adapt it to another unsupported layer (e.g. `batchNormalizationLayer`):

1. Rename the class and its file to match.
2. Replace the `Weights`/`Bias` learnables with the target layer's learnables
   from the recipe table (e.g. `Scale`, `Offset`), keeping the original parameter
   names, and add any **state constants** (e.g. `TrainedMean`,
   `TrainedVariance`, `Epsilon`) as ordinary non-learnable properties.
3. Replace the convolution body of `predict` with the target layer's forward
   math, keeping output sizes derived from the arrays so they stay fixed-size.
4. Copy the trained parameters across with `replaceLayer` and run the step-6
   check against the original network before codegen.

----

Copyright 2026 The MathWorks, Inc.

----

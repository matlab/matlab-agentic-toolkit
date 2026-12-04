# Coder Directives Reference

All `coder.*` API functions for controlling code generation behavior.

## coder.extrinsic — MATLAB-Only Functions

Declares functions that should not be compiled. Behavior differs by target:
- **MEX:** Extrinsic function executes in MATLAB at runtime via callback.
- **lib/dll/exe:** Extrinsic calls are excluded entirely — no C/C++ output. Use only with `coder.const` for compile-time evaluation.

```matlab
function y = myFunc(x) %#codegen
    coder.extrinsic('loadConfigFromFile');
    config = coder.const(loadConfigFromFile('params.mat'));  % or coder.load('params.mat') for a MAT-file
    y = x * config.gain;
end
```

**Use only for:** (1) MEX-time debugging/visualization, (2) compile-time constants with `coder.const` in portable targets.

Declare `coder.extrinsic` at the top level of the function, not inside an `if` or `coder.target` branch; codegen rejects it there with *Calls to coder.extrinsic may only appear at the top-level*.

## coder.target — Specialize for Code Generation

Branch between MATLAB and generated code paths. The inactive branch is eliminated from generated code.

```matlab
function y = compute(x) %#codegen
    if ~coder.target('MATLAB')
        y = optimizedCompute(x);
    else
        try, y = compute_reference(x); plot(y);
        catch e, warning(e.message); y = zeros(size(x)); end
    end
end
```

Common targets: `'MATLAB'`, `'MEX'`, `'Sfun'`, `'Rtw'` (standalone), `'Custom'`.

## coder.const — Constant Folding

Evaluate expressions at code generation time to eliminate runtime cost.

```matlab
%#codegen
lut = coder.const(computeLookupTable(params));

coder.extrinsic('jsondecode', 'fileread');
cal = coder.const(jsondecode(fileread('sensor.json')));
```

**Function handle form:** `coder.const(@func, arg1, ...)`

```matlab
%#codegen
fd = coder.const(@deblank, f);  % built-in OK
```

## coder.load — Load MAT-File Data at Compile Time

Read a MAT-file during code generation. The values become constants in the generated code for every target, MEX included, and no `coder.extrinsic` is needed.

```matlab
%#codegen
S = coder.load('params.mat', 'p');   % load only variable p
y = filter(S.p.b, 1, x);
```

`load` and `coder.load` both read MAT-files, at different times:

- `load` is automatically extrinsic. In MEX it reads the file in MATLAB at run time, so tuned values take effect without rebuilding, and it needs no `coder.extrinsic` declaration. Standalone targets do not support `load`.
- `coder.load` fixes the data at compile time, so it also works in standalone code.

To tune values with the MEX and build the tuned values into standalone code, call `load` in a `coder.target('MEX')` branch and `coder.load` otherwise. To read data at run time in standalone code, write it to a `.coderdata` file with `coder.write` in MATLAB, and read it with `coder.read` in the generated code. `coder.read` cannot read MAT-files. If the data size can change after code generation, write the file with a variable-size `TypeHeader` that has upper bounds, for example `coder.write('b.coderdata', b, TypeHeader=coder.typeof(b, [1 64], [false true]))`. For formats `coder.load` cannot read, such as JSON, use `coder.extrinsic` with `coder.const`.

## coder.mustBeConst — Require Compile-Time Constant Inputs

Enforce in an `arguments` block that a parameter must be a compile-time constant.

```matlab
function y = filterData(x, options) %#codegen
    arguments
        x (:,:) double
        options.Method (1,:) char {coder.mustBeConst}
        options.Order (1,1) uint32 {coder.mustBeConst} = uint32(4)
    end
    switch options.Method
        case 'lowpass', y = lpFilter(x, options.Order);
        case 'highpass', y = hpFilter(x, options.Order);
    end
end
```

| | `coder.mustBeConst` | `coder.const()` |
|---|---|---|
| Where | Callee's `arguments` block | Caller's code |
| Effect | Error if caller passes non-constant | Evaluates expression at compile time |
| Use when | Authoring — enforce the contract | Calling — make a value constant |

Use for: string/char algorithm selectors, mode flags, enum selectors in `switch`.

## coder.ignoreConst / coder.ignoreSize — Prevent Specialization

Prevent the code generator from creating multiple specialized function variants (reduces binary bloat).

```matlab
%#codegen
result = processData(coder.ignoreConst(mode), coder.ignoreSize(data));
```

- `coder.ignoreConst(arg)` — multiple call sites pass different constant values
- `coder.ignoreSize(arg)` — multiple call sites pass different-sized inputs

## coder.inline — Inlining Control

Control inlining for speed vs. binary size.

```matlab
function y = fastKernel(x) %#codegen
    coder.inline('always');  % force inline for hot path
    y = x .* x + 2*x;
end

% At call site:
y = coder.inlineCall(@fastKernel, x);    % force inline this call
z = coder.nonInlineCall(@bigUtility, x); % prevent inline this call
```

Use `'always'` on small utility methods (getters, converters, math helpers). Use `'never'` for large functions where binary size matters.

## coder.unroll — Loop Unrolling

Expands a loop into sequential statements at compile time — enables per-iteration type inference.

```matlab
%#codegen
y = zeros(3, 1);
coder.unroll();
for i = 1:3
    y(i) = rand();
end
```

```c
y[0] = b_rand();
y[1] = b_rand();
y[2] = b_rand();
```

**Use for:** Small, tight loops where removing loop overhead improves performance.

**Automatic unrolling:** The code generator unrolls loops that index into heterogeneous cell arrays, `varargin`, or `varargout`, and loops with fewer than 5 iterations (default threshold). Use `coder.unroll` to force unrolling when the heuristics miss.

*Unable to determine the value of the index for the repeating variable 'varargin' because of failed loop unrolling*, together with *Loop unrolling failed because the number of iterations is unknown*, means the loop bound is a run-time value, which `coder.unroll` cannot fix. Loop over the compile-time count and test the run-time bound inside:

```matlab
coder.unroll();
for i = 1:numel(varargin)       % not 1:n, where n is a run-time input
    if i <= n
        out = out + double(sum(varargin{i}(:)));
    end
end
```

**Don't unroll:** Large loops — unrolling can significantly increase code generation time and generate inefficient code.

**Conditional unrolling** (`flag` must be constant at code generation time):

```matlab
%#codegen
y = zeros(n, 1);
coder.unroll(n < 10);   % unrolls only when n < 10
for i = 1:n
    y(i) = rand();
end
```

**Force unrolling over `varargin`:**

```matlab
function out = processInputs(varargin) %#codegen
    coder.unroll();
    for i = 1:nargin
        out{i} = sanitizeAndConvert(varargin{i});
    end
end
```

## coder.noImplicitExpansionInFunction — Eliminate Broadcast Overhead

Tells codegen all binary operands have matching sizes — eliminates runtime size checks, temp buffers, and expansion loops.

```matlab
function y = processColumns(A, B) %#codegen
    coder.noImplicitExpansionInFunction;
    y = A .* B + A;  % direct element-wise C, no size checks
end
```

**Don't use** when function intentionally broadcasts (scalar bias, row-mean subtraction).

**Fine-grained:** `result = coder.sameSizeBinaryOp(@times, x, weights);` (single expression only).

## coder.varsize — Variable-Size Declarations

Always provide upper bounds when possible — enables static allocation.

```matlab
%#codegen
coder.varsize('y', [1 1000]);           % max 1x1000, static allocation
coder.varsize('result', [100 3], [1 0]); % first dim variable (max 100), second fixed
coder.varsize('tokens');                  % no bounds — requires DMA (less optimal)
```

Without bounds, the code generator must use dynamic memory allocation.

## coder.nullcopy — Uninitialized Array Allocation

Allocate without zero-initialization when every element will be written before read. Eliminates `memset` cost in the generated C/C++ — use as the default for preallocations where the algorithm guarantees full coverage.

```matlab
%#codegen
% Simple loop — every element written
y = coder.nullcopy(zeros(1, n));
for i = uint32(1):uint32(n), y(i) = x(i) * 2 + 1; end

% Replacing a growing array with preallocated buffer
result = coder.nullcopy(zeros(numFrames * frameSize, 1));
for k = 1:numFrames
    idx = (k-1)*frameSize + (1:frameSize);
    result(idx) = computeFrame(k);
end

% Complex arrays — pass the type hint inside
X = coder.nullcopy(complex(zeros(fftSize, numChannels)));
for ch = 1:numChannels
    X(:, ch) = fft(signal(:, ch), fftSize);
end
```

**Use `coder.nullcopy` when:**
- A loop writes every element before any read (e.g., FFT buffers, per-bin/per-frame outputs)
- A fixed-size output is populated element-by-element or slice-by-slice with full coverage
- Replacing `x = [x; newData]` growth patterns with preallocated arrays

**Do NOT use when:**
- Array is an accumulator initialized to zero (`sum = 0; sum = sum + x`)
- Writes are conditional — some elements may remain uninitialized on certain code paths
- Buffer may be partially filled (e.g., early-exit loops, variable output length trimmed afterward)
- Array elements are read before all are written (e.g., stencil/neighbor operations)

## coder.isRowMajor / coder.isColumnMajor — Layout-Aware Iteration

Compile-time constants for writing iteration patterns optimal for both memory layouts.

```matlab
function B = processMatrix(A, rows, cols) %#codegen
    B = coder.nullcopy(zeros(rows, cols));
    if coder.isRowMajor
        for i = 1:rows, for j = 1:cols, B(i,j) = A(i,j)*2; end, end
    else
        for j = 1:cols, for i = 1:rows, B(i,j) = A(i,j)*2; end, end
    end
end
```

Use for multi-dimensional iteration in performance-critical code targeting both layouts. Skip for column-major-only code or element-wise vectorized operations.

## coder.ceval — Call External C/C++ Code

See [write-c-interop.md](write-c-interop.md) for full documentation on calling C/C++ functions, passing arguments by reference (`coder.ref`/`coder.wref`/`coder.rref`), header/build configuration (`coder.cinclude`, `coder.updateBuildInfo`), `coder.opaque`, and memory safety constraints.

----

Copyright 2026 The MathWorks, Inc.

----

# Verify Generated Code Against MATLAB

Confirm that generated C/C++ code (MEX or standalone) produces numerically equivalent results to the original MATLAB function using reusable tests.

## Verification Approaches

Choose by situation, then by whether MATLAB Test is installed:

| Situation | MATLAB Test available | Without MATLAB Test |
|-----------|-----------------------|---------------------|
| New tests for one function | `matlabtest.coder.TestCase` | `coder.runTest` + test script with `assert` |
| New tests for several entry points in one MEX/LIB/DLL | `matlabtest.coder.MATLABCoderTester` + `addEntryPointFunction` | `coder.runTest` with a multi-function MEX |
| Existing `matlab.unittest` tests or scripts to reuse unchanged | `matlabtest.coder.MEXReplacementTestSuite` (R2025a) | `coder.runTest`, one test file per call |

```matlab
hasMLTest = ~isempty(ver('matlabtest'));
hasSuite  = hasMLTest && ~isMATLABReleaseOlderThan("R2025a");  % MEXReplacementTestSuite
```

**Testing library behavior.** Always test how lib/dll/exe code behaves with a MEX that keeps `IntegrityChecks` on: it runs the same generated algorithm and reports an out-of-bounds index or size mismatch as an error. Do not turn the checks off to imitate standalone code or to explore edge cases; without them a violation can corrupt data or crash MATLAB. With Embedded Coder, additionally qualify the library code with SIL, and set `cfg.RuntimeChecks = true` on the lib config so the SIL build also reports violations.

**Decision rule:** if the user already has tests, reuse them — do not rewrite them as new test classes. With MATLAB Test (R2025a+), use `MEXReplacementTestSuite` instead of `coder.runTest`: it runs whole folders, projects, or requirement-linked tests in one call, returns `TestResult` objects, and works with runner plugins (coverage, reports, CI).

## Workflow: matlabtest.coder.TestCase (one function)

### Step 1: Write a Test Class

```matlab
classdef tMyFunction < matlabtest.coder.TestCase

    properties (TestParameter)
        inputCase = struct( ...
            'nominal', struct('x', randn(100,1)), ...
            'zeros',   struct('x', zeros(100,1)), ...
            'ones',    struct('x', ones(100,1)))
    end

    methods (TestClassSetup)
        function buildMex(testCase)
            inputType = {coder.typeof(zeros(100,1))};
            testCase.BuildResults = build(testCase, 'myFunction', ...
                Inputs=inputType);
        end
    end

    properties
        BuildResults
    end

    methods (Test)
        function testEquivalence(testCase, inputCase)
            executionResults = execute(testCase, ...
                testCase.BuildResults, Inputs={inputCase.x});
            verifyExecutionMatchesMATLAB(testCase, executionResults, ...
                AbsTol=1e-12, RelTol=1e-12);
        end

        function testWithTolerance(testCase)
            x = randn(100, 1) * 1e6;
            executionResults = execute(testCase, ...
                testCase.BuildResults, Inputs={x});
            verifyExecutionMatchesMATLAB(testCase, executionResults, ...
                AbsTol=1e-8, RelTol=1e-12);
        end
    end

end
```

### Step 2: Run the Tests

```matlab
results = runtests('tMyFunction');
disp(results)
```

### Key Design Points

1. **Build in `TestClassSetup` when all tests share the same input types.** If different tests need different input type specifications (e.g., fixed-size vs. variable-size), build separately per test or per parameter group.
2. **Use `execute` with `Inputs` name-value** — pass runtime inputs as a cell array.
3. **`verifyExecutionMatchesMATLAB` does the comparison** — it runs the original MATLAB function internally and compares outputs. You do not call the MATLAB function yourself.
4. **Tolerances** — pass `AbsTol` and `RelTol` to `verifyExecutionMatchesMATLAB` for floating-point outputs, for MEX and SIL, unless there is a strong reason to compare exactly, for example a `double` that only holds flag values such as 0 and 1. Generated code can differ from MATLAB in the last bits (see "Floating-Point Differences"). **The tolerance class must match the output class:** a double tolerance is ignored for `single` outputs, so the comparison becomes exact. Use `RelTol=single(1e-5)`.
5. **`build` takes one function name.** For several functions in one MEX/LIB/DLL, use `MATLABCoderTester` (next section). Passing a string array of names errors. Adding entry points through `CodeGenerationArguments` builds, but `execute` then fails with or without `EntryPoint=`.
6. **Pre-generated MEX** — `execute(testCase, "codegen/myFunction_mex." + mexext, Inputs={x})` runs an existing MEX without `build`, followed by `verifyExecutionMatchesMATLAB` as usual. A folder path instead of a MEX file path needs R2026b or later. Pre-generated LIB code needs its `_sil` MEX — a plain LIB folder errors because it contains no MEX file.
7. **Codegen supports fewer types than MATLAB.** Expect build errors for some type/function pairs (e.g., `std` on `int32` works in MATLAB but fails code generation). Report these to the user; do not cast inputs to make the build pass.
8. **Size differences are real findings.** Example: `x(x > t)` with scalar `x` and no match is 0×0 in MATLAB but 1×0 from code generated for a `1x:Inf` input. Report the mismatch; do not loosen the test to hide it.

### Qualification Variants

| Method | Behavior on Failure |
|--------|-------------------|
| `verifyExecutionMatchesMATLAB` | Records failure, continues running other tests |
| `assertExecutionMatchesMATLAB` | Fails current test, continues other tests |
| `assumeExecutionMatchesMATLAB` | Marks test as filtered (incomplete), continues |
| `fatalAssertExecutionMatchesMATLAB` | Stops entire test suite |

Use `verify` for most cases. Use `assert` when later test steps depend on this check passing.

### SIL Configuration (requires Embedded Coder)

```matlab
% TEMPLATE — not executable: replaces the TestClassSetup block of tMyFunction above
methods (TestClassSetup)
    function buildSil(testCase)
        inputType = {coder.typeof(zeros(100,1))};
        testCase.BuildResults = build(testCase, 'myFunction', ...
            Inputs=inputType, Configuration='lib');
    end
end
```

Pass `Configuration='lib'` or `Configuration='dll'` to `build`. This generates SIL-wrapped standalone code. The `execute` and `verifyExecutionMatchesMATLAB` calls remain identical.

## Workflow: Multiple Entry Points (MATLABCoderTester)

Use when several MATLAB functions are generated into **one** MEX, static library, or DLL and each needs an equivalence test. Requires MATLAB Test (R2023a+). A plain `matlab.unittest.TestCase` is enough.

```matlab
classdef tCodecLib < matlab.unittest.TestCase

    properties (Access = private)
        Tester
    end

    methods (TestClassSetup)
        function buildLibrary(testCase)
            bytes = coder.typeof(uint8(0), [1 Inf]);
            t = matlabtest.coder.MATLABCoderTester.forLIBCoderConfiguration( ...
                "encode", Inputs={bytes, uint8(0)});
            addEntryPointFunction(t, "decode", {bytes, uint8(0)});
            addEntryPointFunction(t, "checksum", {bytes});
            build(t, testCase);
            testCase.Tester = t;
        end
    end

    methods (Test)
        function decodeMatchesMATLAB(testCase)
            execute(testCase.Tester, testCase, ...
                Inputs={uint8('abc'), uint8(5)}, EntryPoint="decode");
            testCase.verifyThat(testCase.Tester, ...
                matlabtest.constraints.ExecutionMatchesMATLAB);
        end

        function checksumMatchesMATLAB(testCase)
            execute(testCase.Tester, testCase, ...
                Inputs={uint8([100 100 100])}, EntryPoint="checksum");
            testCase.verifyThat(testCase.Tester, ...
                matlabtest.constraints.ExecutionMatchesMATLAB);
        end
    end

end
```

Rules:

- **Factories:** `forMEXCoderConfiguration`, `forLIBCoderConfiguration`, `forDLLCoderConfiguration` — each takes `(fcnName, Configuration=, Inputs=, PreserveInFolder=)`. Pass a `coder.config` object to `Configuration` to tune the build.
- **LIB/DLL testers build and run SIL automatically** (Embedded Coder required). No `VerificationMode` setting needed.
- **`EntryPoint=` is required** on every `execute` when the build has more than one entry point. It is **rejected** for a MEX with one entry point.
- **Tolerance:** for floating-point outputs, pass `Within=`: `ExecutionMatchesMATLAB(Within=matlab.unittest.constraints.RelativeTolerance(1e-12))`. Match the tolerance class to the output class (`single(1e-5)` for `single`).

## Workflow: Reuse Existing Tests (MEXReplacementTestSuite)

**Preferred** whenever the user has existing `matlab.unittest` tests (class-based, function-based, or script-based) and MATLAB Test R2025a+ is available. The suite reruns the unchanged tests with every call to a MATLAB function replaced by its MEX entry point. Do not rewrite the tests.

### Step 1: Generate one MEX with an entry point per function

Name each entry point after the MATLAB function the tests call. Choose input types from how the tests call each function (see "Input Type Specification" in `references/generate-code.md`).

```matlab
srcDir = fullfile(pwd, "src");
buildDir = fullfile(pwd, "build");
addpath(srcDir)                                   % codegen must find the sources
codegen("-config", coder.config("mex"), ...
    "myFilter",     "-args", {coder.typeof(0, [1 Inf]), 0}, ...
    "computeStats", "-args", {coder.typeof(0, [1 Inf])}, ...
    "checksum",     "-args", {coder.typeof(uint8(0), [1 Inf])}, ...
    "-d", fullfile(buildDir, "mexsrc"), "-o", fullfile(buildDir, "srcMex"));
```

One MEX per function also works: pass a string array of MEX names to the factory, for example `["myFilter_mex", "computeStats_mex"]`.

### Step 2: Put the MEX AND the functions under test on the path

```matlab
addpath(buildDir)   % folder containing srcMex.<mexext>
addpath(srcDir)     % functions under test — the tests' own PathFixture is too late
```

### Step 3: Create and run the suite

```matlab
import matlabtest.coder.MEXReplacementTestSuite
suite = MEXReplacementTestSuite.fromFolder("tests", "srcMex");
results = run(suite);
disp(table(results))
```

Factories: `fromFolder`, `fromFile`, `fromClass`, `fromMethod`, `fromName`, `fromNamespace`, `fromProject`, `fromRequirements`. Signature `(source, mexFcn[, selector], Name=Value)` with the usual `TestSuite` filters (`IncludingSubfolders`, `Name`, `Tag`, `ProcedureName`, ...). Suites run only programmatically, not from the Test Browser. Combine with plain MATLAB suites in one `run([suiteMex suiteMATLAB])`.

### Path and state rules

| Symptom | Cause | Fix |
|---------|-------|-----|
| Every replaced call errors that the MEX function (for example `srcMex` or `srcLib_sil`) is undefined | MEX is only in the current folder, not on the path | `addpath` the folder that contains the MEX |
| Every test errors in suite setup, saying a function under test is not on the path | Functions under test are not on the path when the suite starts | `addpath` the source folder before `run` |
| After a failed run, every test errors in suite setup about a conflicting file | The failed run left a `<fcn>.<mexext>` file next to the source file | Delete the file named in the error, then rerun. `clear mex; clear functions` does not reliably remove it. |
| Teardown warns "These MEX functions were not called when the tests ran" | No call was replaced — results reflect MATLAB, not generated code | Fix the path or MEX entry-point names; treat that run as invalid |

Save the path with `oldPath = path;` before `addpath` and restore it with `path(oldPath)` afterwards.

### SIL: run existing tests against the standalone library (Embedded Coder)

Build a LIB with `VerificationMode="SIL"` and pass the generated `_sil` MEX to the factory. The suite has **no** `Configuration` option — if a user asks for one, say it does not exist and build the SIL MEX instead.

```matlab
cfg = coder.config("lib");
cfg.VerificationMode = "SIL";
codegen("-config", cfg, ...
    "myFilter",     "-args", {coder.typeof(0, [1 Inf]), 0}, ...
    "computeStats", "-args", {coder.typeof(0, [1 Inf])}, ...
    "checksum",     "-args", {coder.typeof(uint8(0), [1 Inf])}, ...
    "-d", fullfile(buildDir, "libsrc"), "-o", "srcLib");
addpath(pwd)        % srcLib_sil.<mexext> is written to the current folder
suite = MEXReplacementTestSuite.fromFolder("tests", "srcLib_sil");
results = run(suite);   % output shows "### Starting SIL execution"
clear srcLib_sil        % stop the SIL application
```

- **SIL MEX name:** a LIB with several entry points produces `<o>_sil`. A **single-entry** LIB ignores `-o` and produces `<fcn>_sil`.
- **Coverage of the generated code:** also set `cfg.CodeCoverage = true` and add `matlabtest.coder.plugins.GeneratedCodeCoveragePlugin` to a `testrunner` (LIB targets only; Windows and Linux). For coverage analysis, reports, and CI, use the **matlab-run-tests** skill.

## Choosing Input Types from Existing Tests

Derive the entry-point types from how the tests call each function: see "Input Type Specification" in `references/generate-code.md`. When the existing tests run against the MEX or SIL code:

- **Prefer `[1 Inf]` over `[Inf Inf]`** for functions that call `sum`, `mean`, `max`, and similar without a dimension argument. With `[Inf Inf]`, code generation succeeds, but calling the MEX with a row errors at run time. With `IntegrityChecks = false`, there is no error and the function reduces along dimension 1 instead: `sum` of a 1×3 row returns the 1×3 row, not a scalar.
- **A `[1 Inf]` type accepts a 0×0 empty** (e.g., `uint8([])`) and matches MATLAB. No separate empty signature is needed.
- **Keep the classes the tests use** (`uint8`, `single`, ...). A MEX built for `double` errors when a test passes `uint8`.

## Workflow: coder.runTest (fallback)

Use when MATLAB Test is not installed, or before R2025a. `coder.runTest` runs one test file — script, function-based, or class-based — with calls to the MATLAB function replaced by the MEX. It returns no output; class- and function-based tests print their `TestResult` summary. For several test files, runner plugins, or CI, prefer `MEXReplacementTestSuite`.

### Step 1: Write a Test Script with Assertions

The script must call the original MATLAB function and contain `assert` statements. Without assertions, a script run under `coder.runTest` prints nothing and proves nothing. Compare floating-point results with a tolerance (`abs(result - expected) <= tol`) rather than `==` or `isequal`, unless the values are flags or other exactly held values.

```matlab
%% test_myFunction.m
% Test script for verifying myFunction MEX equivalence
input1 = randn(100, 1);
result = myFunction(input1);
assert(numel(result) == 100, 'Output size mismatch');
assert(all(isfinite(result)), 'Non-finite values in output');

result2 = myFunction(zeros(100, 1));
assert(max(abs(result2)) < 1e-10, 'Zero input should produce near-zero output');
```

Run it once in MATLAB (`run('test_myFunction.m')`) to confirm it passes against the interpreted function before testing the MEX.

### Step 2: Generate MEX and Run with coder.runTest

```matlab
% Generate and test in one command:
codegen myFunction -args {coder.typeof(zeros(100,1))} -test test_myFunction

% Or generate first, then replace calls to myFunction with myFunction_mex:
codegen myFunction -args {coder.typeof(zeros(100,1))}
coder.runTest('test_myFunction', 'myFunction')

% Explicit MEX name / several functions in one MEX:
coder.runTest('test_myFunction', 'myFunction', 'myFunction_optimized_mex')
coder.runTest('testScript', {'func1', 'func2'}, 'multiFuncMex')
```

Pass the test by name with the test file on the path; a relative file path is not located.

### Step 3: Interpret Results

- **No error:** all assertions passed with the MEX — generated code is equivalent.
- **Assertion error:** the MEX produces different results. Inspect which assertion failed.
- **Runtime error:** read the message (common causes: input size/type mismatch with the codegen spec, out-of-bounds access, unsupported operation).

### SIL Verification (requires Embedded Coder)

```matlab
cfg = coder.config('lib');
cfg.VerificationMode = 'SIL';
codegen -config cfg myFunction -args {coder.typeof(zeros(100,1))}
coder.runTest('test_myFunction', 'myFunction', 'myFunction_sil')
```

SIL compiles and runs the actual standalone library code through a MEX wrapper, giving higher confidence than MEX alone that the deployed code is correct.

## Key Functions

| Function | Purpose | Toolbox | Since |
|----------|---------|---------|-------|
| `matlabtest.coder.TestCase` | Base class for single-function equivalence tests (`build`, `execute`, `verifyExecutionMatchesMATLAB`) | MATLAB Test | R2023a |
| `matlabtest.coder.MATLABCoderTester` | Build and execute several entry points of one MEX/LIB/DLL | MATLAB Test | R2023a |
| `addEntryPointFunction` | Add an entry point to a `MATLABCoderTester` | MATLAB Test | R2023a |
| `matlabtest.constraints.ExecutionMatchesMATLAB` | Constraint comparing a tester's execution with MATLAB (`Within=`) | MATLAB Test | R2023a |
| `matlabtest.coder.MEXReplacementTestSuite` | Run existing tests with MATLAB calls replaced by MEX/SIL | MATLAB Test | R2025a |
| `coder.runTest` | Run one test file replacing MATLAB calls with MEX | MATLAB Coder | R2012a |
| `codegen ... -test testFile` | Generate MEX and run a test in one command | MATLAB Coder | R2012a |

## Conventions

- Reuse the user's existing tests when they exist; write new test classes only when there are none
- Test with representative inputs including edge cases (zeros, large values, empty, boundary sizes)
- For floating-point differences use tolerances whose class matches the output class. Differences below 1e-10 relative between MEX and MATLAB are normal due to different math libraries
- Restore the MATLAB path and current folder after verification runs
- Use SIL (with Embedded Coder) when you need higher confidence that standalone lib/dll code matches MATLAB — SIL tests the actual deployed code path, not just MEX

## Floating-Point Differences

Generated code may produce small numerical differences compared to MATLAB due to:
- Different FFT implementations (portable radix-2 vs. FFTW/MKL)
- Different SIMD instruction ordering
- Compiler optimization reordering of floating-point operations

These are **expected** for MEX and SIL. For adaptive algorithms (filters, optimizers), small per-step differences can accumulate over many iterations. Use appropriate tolerances based on the algorithm's sensitivity, not a blanket epsilon.

## Related references

- `references/generate-code.md` — generating the MEX or standalone code to be verified
- **matlab-run-tests** skill — generated-code coverage analysis, reports, and CI

----

Copyright 2026 The MathWorks, Inc.

----

# Confidence Intervals and Profile Likelihood

Compute confidence intervals after fitting with `sbiofit` (via `fitproblem`).

**Restriction:** `sbioparameterci` does NOT support NLME results (`sbiofitmixed`).

## Gaussian (Asymptotic) CI — Fast Default

```matlab
ciResults = sbioparameterci(fitResults);
disp(ciResults.Results);
plot(ciResults);
```

## Profile Likelihood CI — Accurate for Nonlinear Models

```matlab
ciPL = sbioparameterci(fitResults, 'Type', 'ProfileLikelihood');
disp(ciPL.Results);
plot(ciPL);  % shows log-likelihood profile curves with CI bounds (the only way to see them)
```

The `plot` method automatically shows profile likelihood curves.

## Options

```matlab
% Custom confidence level (default Alpha=0.05 -> 95% CI)
ci90 = sbioparameterci(fitResults, 'Type', 'ProfileLikelihood', 'Alpha', 0.10);

% UseParallel="auto" needs R2026b+; on R2026a pass true or false
ciPar = sbioparameterci(fitResults, 'Type', 'ProfileLikelihood', UseParallel="auto");
```

| Type | Speed | Accuracy | Use when |
|------|-------|----------|----------|
| `'Gaussian'` (default) | Fast | Approximate | Quick check, well-behaved problems |
| `'ProfileLikelihood'` | Slower | More accurate for nonlinear | Final results, parameter identifiability |

## Accessing `.Results` Table Columns

The `.Results` table has specific column types — using the wrong indexing errors:

| Column | Type | Access Pattern |
|--------|------|---------------|
| `Name` | cell array of char | `Results.Name{i}` |
| `Estimate` | double | `Results.Estimate(i)` |
| `ConfidenceInterval` | Nx2 double | `Results.ConfidenceInterval(i,:)` |
| `Status` | categorical | `Results.Status(i)` (NOT `{i}`) |

```matlab
for i = 1:height(ciResults.Results)
    fprintf('%s: %.3f [%.3f, %.3f] (%s)\n', ...
        ciResults.Results.Name{i}, ...
        ciResults.Results.Estimate(i), ...
        ciResults.Results.ConfidenceInterval(i,1), ...
        ciResults.Results.ConfidenceInterval(i,2), ...
        string(ciResults.Results.Status(i)));
end
```

## Prediction Confidence Intervals

For confidence/prediction bands on model output (not parameter CIs):

```matlab
predCI = sbiopredictionci(fitResults);  % times come from the fit; no OutputTimes option
plot(predCI);
```

`sbiopredictionci` also supports `UseParallel="auto"` (R2026b+; R2026a takes `true`/`false`).

----

Copyright 2026 The MathWorks, Inc.

----

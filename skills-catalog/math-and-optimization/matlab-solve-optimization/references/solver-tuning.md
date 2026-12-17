# Solver-Specific Tuning Guide

Start every solve with default options (SKILL.md §2.2). Apply an item below only when the problem has the stated characteristic **and** a default run shows the problem it addresses (too slow, stalled, noisy, poor result), or when the user asks for it.

## fminunc

- Always prefer `fminunc` for unconstrained nonlinear problems where gradients can be computed or estimated and Optimization Toolbox is installed.
- **Thousands of variables, no Hessian supplied: set `HessianApproximation="lbfgs"` from the start** — same reason as for `fmincon` below (the default dense BFGS matrix is n-by-n).
  ```matlab
  options = optimoptions("fminunc", HessianApproximation="lbfgs");   % n is large; dense BFGS would not scale
  ```
- For large-scale problems (500+ variables) where the default run is too slow or runs out of memory, options to reduce run-time:
    - Set `HessianApproximation` to `"lbfgs"` (if not already set):
      ```matlab
      options = optimoptions("fminunc", HessianApproximation="lbfgs");
      ```
    - When exact gradient computation is available, try the trust-region algorithm:
      ```matlab
      options = optimoptions("fminunc", Algorithm="trust-region", SpecifyObjectiveGradient=true);
      ```
    - When exact gradient AND Hessian computations are available, use trust-region:
      ```matlab
      options = optimoptions("fminunc", Algorithm="trust-region", SpecifyObjectiveGradient=true, HessianFcn="objective");
      ```

## fmincon

- Always prefer `fmincon` for constrained nonlinear problems where gradients can be computed or estimated and Optimization Toolbox is installed.
- The default algorithm is `interior-point`. Use for large-scale problems with 300-500+ variables and constraints.
- **Thousands of variables, no Hessian supplied: set `HessianApproximation="lbfgs"` from the start.** This is a problem requirement, not a pre-emptive tweak (SKILL.md §2.2). The default `"bfgs"` stores a dense n-by-n matrix (8·n² bytes: 0.8 GB at 10,000 variables, 20 GB at 50,000), and its cost per iteration grows much faster than that — in R2026b a 4,000-variable bound-constrained `fmincon` problem took 46 s with `"bfgs"` and 0.3 s with `"lbfgs"`, reaching the same objective. Skip this when you supply the Hessian (`HessianFcn`) or the problem has only a few hundred variables.
  ```matlab
  options = optimoptions("fmincon", HessianApproximation="lbfgs");   % n is large; dense BFGS would not scale
  ```
- For large-scale problems (500+ variables and constraints) where the default run is too slow or runs out of memory, options to reduce run-time:
    - Set `HessianApproximation` to `"lbfgs"` (if not already set):
      ```matlab
      options = optimoptions("fmincon", HessianApproximation="lbfgs");
      ```
    - Set `SubproblemAlgorithm` to `"cg"`:
      ```matlab
      options = optimoptions("fmincon", SubproblemAlgorithm="cg");
      ```
    - Or both. **Trade-off:** Both can reduce accuracy of the final result.
- For problems involving numerical simulation, integration, or ODE solves (e.g., `ode45`, `ode23s`, Simulink), if the default run stops early on a small step (`exitflag` 2) or makes erratic progress because finite-difference gradients are noisy:
    - Increase `FiniteDifferenceStepSize` 2-3 orders of magnitude above default (`sqrt(eps)`) to smooth numerical noise:
      ```matlab
      options = optimoptions("fmincon", FiniteDifferenceStepSize=1e-6);
      ```
    - Try central differencing for a smoothing effect (costs more function evaluations):
      ```matlab
      options = optimoptions("fmincon", FiniteDifferenceType="central");
      ```

## patternsearch

- Always prefer `patternsearch` for nonlinear problems where gradients cannot be computed or estimated and Global Optimization Toolbox is installed.
- Do NOT tighten `MeshTolerance` (the primary convergence tolerance) too much — this causes many unnecessary stalled iterations at the end with no improvement.
- Prefer the NUPS algorithm for problems involving numerical simulation, ODE, or PDE solves:
  ```matlab
  options = optimoptions("patternsearch", Algorithm="nups");
  ```

## intlinprog

- Do NOT set `AbsoluteGapTolerance` and `RelativeGapTolerance` artificially high (e.g., 1 or higher) to trigger early stopping for sub-optimal integer feasible solutions. Instead, set a time or node limit and retrieve the integer feasible result from `x` if `exitflag >= 0`.
- To collect multiple integer feasible solutions, use the built-in output function `savemilpsolutions`:
  ```matlab
  options = optimoptions("intlinprog", OutputFcn=@savemilpsolutions);
  ```
  This stores feasible points in a matrix named `xIntSol` in the base workspace.

## quadprog

- The default algorithm is `interior-point-convex` with both sparse and dense implementations. It routes automatically based on the storage scheme of the input Hessian matrix `H`.
- It can sometimes be advantageous to run the sparse version on naturally dense problems:
  ```matlab
  options = optimoptions("quadprog", LinearSolver="sparse");
  ```
- For small to medium-size problems (under 500 variables and constraints), the `active-set` algorithm can be more effective, especially for over-constrained problems.

## lsqnonlin and lsqcurvefit

All advice below applies equally to both solvers.

- Always use `lsqnonlin` or `lsqcurvefit` for nonlinear least-squares problems. Both can solve constrained least-squares problems with linear or nonlinear constraints (the default algorithm switches to `interior-point` in this case).
- If they fail to solve a constrained nonlinear least-squares problem, re-code and try `fmincon`.
- For curve fitting, start with a single solve from a data-informed initial guess. Add `MultiStart` only if the fit is poor (large residuals, `exitflag <= 0`, or parameters at their bounds) or the user asks for robustness — see the escalation discipline under MultiStart and GlobalSearch.
- For very large-scale problems (many variables or observations):
    - Use conjugate-gradient linear system solves with trust-region-reflective:
      ```matlab
      options = optimoptions("lsqnonlin", SubproblemAlgorithm="cg");
      ```
    - If the Jacobian-vector product can be efficiently computed with less memory or operations, use a Jacobian multiply function:
      ```matlab
      options = optimoptions("lsqnonlin", JacobianMultiplyFcn=@myjacobmult);
      ```
- The Levenberg-Marquardt algorithm can solve bound-constrained least-squares problems:
  ```matlab
  options = optimoptions("lsqnonlin", Algorithm="levenberg-marquardt");
  ```

## surrogateopt

- Always prefer `surrogateopt` for problems with time-consuming (>15-20 sec per evaluation) functions, including black-box functions or numerical simulations.
- If the default run misses regions you expect to be good, increase the number of initial random samples:
  ```matlab
  options = optimoptions("surrogateopt", MinSurrogatePoints=10*numberOfVariables);
  ```
- If objective/constraint evaluations are available prior to optimization, provide them via `InitialPoints`:
  ```matlab
  options = optimoptions("surrogateopt", InitialPoints=struct("X", xvalues, "Fval", fvals, "Ineq", inequalityValues));
  ```
- For time-consuming problems, every evaluation is valuable. `surrogateopt` returns all evaluated points in the `trials` output (5th output).
- For problems where computation may be interrupted or time-out, enable checkpointing:
  ```matlab
  options = optimoptions("surrogateopt", CheckpointFile="mycheckpoint");
  ```
  Resume with:
  ```matlab
  [x, fval, exitflag, output, trials] = surrogateopt("mycheckpoint");
  ```
- If the user already has simulation data or a trained AI model of the expensive function, that model can serve as the surrogate — see [Design Optimization Using AI Model](https://www.mathworks.com/help/gads/AI-model-optimization.html) (R2026b), which also covers design of experiments (DOE) for building the surrogate.

## ga (Genetic Algorithm)

- Use for mixed-integer nonlinear problems or highly multimodal landscapes where gradient-based methods get trapped.
- If the result needs polishing (for example, a smooth problem where `ga` stops near but not at a minimum), set `HybridFcn` to refine the final result with a gradient-based solver. Only use when the hybrid solver matches the problem structure (e.g., do not use `fmincon` as hybrid for nonsmooth or discontinuous problems):
  ```matlab
  options = optimoptions("ga", HybridFcn=@fmincon);
  ```
- If repeated runs return noticeably different results, increase `PopulationSize` (default is `min(max(10*nvars, 40), 100)`):
  ```matlab
  options = optimoptions("ga", PopulationSize=200);
  ```
- If the solver stalls early, increase `MaxStallGenerations` or `FunctionTolerance`.
- For constrained problems, the penalty-based approach can struggle. Consider `surrogateopt` as an alternative if evaluations are expensive.

## gamultiobj

- Use for multi-objective optimization with 2+ competing objectives.
- Same tuning principles as `ga`: adjust `PopulationSize` and set `HybridFcn` for polishing.
- Increase `ParetoFraction` (default 0.35) if you want more solutions on the Pareto front:
  ```matlab
  options = optimoptions("gamultiobj", ParetoFraction=0.5, PopulationSize=200);
  ```

## particleswarm

- Use for continuous, unconstrained or bound-constrained problems where gradient information is unavailable.
- For solution polishing, set `HybridFcn`. Only use when the hybrid solver matches the problem structure (e.g., do not use `fmincon` as hybrid for nonsmooth problems):
  ```matlab
  options = optimoptions("particleswarm", HybridFcn=@fmincon);
  ```
- If repeated runs on a high-dimensional or multimodal problem return noticeably different results, increase `SwarmSize` (default is `min(100, 10*nvars)`):
  ```matlab
  options = optimoptions("particleswarm", SwarmSize=200);
  ```
- If stalling, increase `MaxStallIterations` or try different `SocialAdjustmentWeight`/`SelfAdjustmentWeight`.

## fminsearch

- Use only when neither Optimization Toolbox nor Global Optimization Toolbox is installed.
- If either toolbox is available, prefer `fminunc` (unconstrained) or `patternsearch` (derivative-free) instead.

## Parallel Evaluation and Time Limits

**`UseParallel`:** In R2026b+, specify `"off"`, `"auto"`, or `"on"`. Logical `true`/`false` is not recommended (still accepted; `true` is stored as `"auto"`).

| Goal | R2026b+ | Before R2026b |
|---|---|---|
| Run serially | `UseParallel="off"` | `UseParallel=false` |
| Use a pool if available, else run serially | `UseParallel="auto"` | `UseParallel=true` |
| Require a pool (error if unavailable) | `UseParallel="on"` | N/A |

**`MaxTime`:** In R2026b+, `fmincon` and `quadprog` support `MaxTime`, and `output.wallclocktime` reports the run duration. `MaxTime` accepts a `duration` or a number of seconds in these solvers, `linprog`, `intlinprog`, `coneprog`, all Global Optimization Toolbox solvers, and `MultiStart`/`GlobalSearch`. `MaxStallTime` (`ga`, `particleswarm`) also accepts a `duration`.
```matlab
% R2026b+
options = optimoptions("fmincon", MaxTime=minutes(2));
opts = optimoptions("quadprog", MaxTime=30);   % 30 seconds
ms = MultiStart(MaxTime=60);                   % 60 seconds
```
- Before R2026b, `fmincon` and `quadprog` have no `MaxTime` — use an `OutputFcn` that returns `stop = true` after a time limit.
- Other solvers (e.g., `lsqnonlin`, `fminunc`) have no `MaxTime`. Verify with `optimoptions('solvername')`.
- Reading `options.MaxTime` back returns a `duration` — compare against `seconds(...)`, not a bare number.

## MultiStart and GlobalSearch

For problems with multiple local minima, use `MultiStart` or `GlobalSearch` to explore the landscape:

```matlab
% Solver-based
ms = MultiStart;
problem = createOptimProblem('fmincon', 'objective', fun, 'x0', x0, ...
    'lb', lb, 'ub', ub, 'options', optimoptions('fmincon', 'Display', 'off'));
[x, fval] = run(ms, problem, 50);  % 50 random start points
```

```matlab
% Problem-based: pass the MultiStart object to solve (run(ms, prob, ...) errors)
ms = MultiStart;
[sol, fval, exitflag, output] = solve(prob, x0, ms, MinNumStartPoints=20);
localMinima = output.local.sol;   % OptimizationValues array of distinct local minima
fprintf('%d distinct minima; objectives:\n', numel(localMinima)); display(localMinima.Objective);

% Custom start points: one column per point for each variable
x0set = optimvalues(prob, x=pts);   % pts is nVars-by-nPoints
[sol, fval] = solve(prob, x0set, ms);
```

**Problem-based outputs:** The 5th output of `solve` is the Lagrange multipliers, not the local solutions. `output.local.sol` holds the distinct local minima (fewer than the number of starts when runs converge to the same point); `localMinima.Objective` and `localMinima.x` return their objectives and variable values. There is no `output.local.fval`. `output.localSolverSuccess` and `output.localSolverTotal` count successful and total local runs.

**Escalation discipline:** Only increase MultiStart/GlobalSearch budgets when one of these holds:
- The incumbent objective keeps improving meaningfully as more starts are added
- Minima dispersion (spread of found local minima) indicates unresolved multimodality
- The user explicitly asks for robustness confidence over runtime

**Confidence vs. objective:** If the best MultiStart/GlobalSearch result matches the single-start objective within tolerance, report that the restart strategy improved robustness or confidence — do not claim a better optimum was found.

Doc references:
- https://www.mathworks.com/help/gads/specify-multistart-start-points-problem.html
- https://www.mathworks.com/help/gads/multiple-local-solutions-problem.html

## Multi-Objective (gamultiobj, paretosearch)

Multi-objective problems are supported in both problem-based and solver-based frameworks. Solutions are returned as `OptimizationValues` objects with a `paretoplot` method for visualizing Pareto fronts (`paretoplot` requires R2024b+).

```matlab
% Problem-based multi-objective
x = optimvar("x", 2, LowerBound=0, UpperBound=5);
prob = optimproblem;
prob.Objective.f1 = x(1)^2 + x(2)^2;
prob.Objective.f2 = (x(1)-2)^2 + (x(2)-2)^2;

[sol, fval] = solve(prob, Solver="paretosearch");   % default for multiobjective is gamultiobj
paretoplot(sol);
```

Doc reference: https://www.mathworks.com/help/gads/multiobjective-optimization-problem-based.html

### Without Global Optimization Toolbox

`gamultiobj` and `paretosearch` need Global Optimization Toolbox, and problem-based `solve` errors on a multiobjective problem without it. With Optimization Toolbox only, sample the front with a loop of single-objective solves (ε-constraint): minimize one objective while capping the other at a range of levels.

```matlab
% f1, f2: optimization expressions in x; x0: initial point struct
[s1, ~, ef1] = solve(optimproblem(Objective=f1), x0);
[s2, ~, ef2] = solve(optimproblem(Objective=f2), x0);
assert(ef1 > 0 && ef2 > 0, "Could not minimize an objective on its own")
epsLevels = linspace(evaluate(f2, s2), evaluate(f2, s1), 11);   % f2 from its best to its value at the f1 optimum

front = nan(numel(epsLevels), 2);
for k = 1:numel(epsLevels)
    prob = optimproblem(Objective=f1);
    prob.Constraints.cap = f2 <= epsLevels(k);
    [sol, fval, exitflag, output] = solve(prob, x0);
    if exitflag > 0
        front(k, :) = [fval, evaluate(f2, sol)];
    else
        fprintf("Level %d (f2 <= %.3g): %s\n", k, epsLevels(k), output.message);
    end
end
front = front(all(isfinite(front), 2), :);   % keep only converged points
```

- Each point is a separate local solve, so check `exitflag` on every one and report how many of the levels converged.
- Tell the user the result is a sampled front (one point per level), not a `paretosearch` Pareto set; add levels where the front bends.
- `fgoalattain` (solver-based) is the alternative: sweep its `weight` (or `goal`) vector over the objectives. Equal steps in the weights give unevenly spaced points, so ε-constraint is usually easier to control.

Doc reference: https://www.mathworks.com/help/optim/ug/fgoalattain.html

----
Copyright 2026 The MathWorks, Inc.
----

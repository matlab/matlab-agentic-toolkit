# Optimization Result Validation Checklist

Doc reference: https://www.mathworks.com/help/optim/solver-outputs-and-iterative-display.html

## Exitflag Interpretation

Exitflag values indicate solver termination status. Meanings vary slightly by solver but follow common patterns:

### Positive Exitflags (Success)

| Exitflag | Meaning | Applies to |
|----------|---------|------------|
| `1` | First-order optimality conditions satisfied (gradient-based) or convergence tolerance met (derivative-free) | Most solvers |
| `2` | Change in `x` or `fval` below tolerance | `fmincon`, `fminunc`, `lsqnonlin`, `patternsearch` |
| `3` | Change in objective below tolerance, or mesh/poll below tolerance | `fmincon`, `patternsearch`, `ga` |
| `4` | Search direction magnitude below tolerance | `fmincon` |
| `5` | Directional derivative below tolerance | `fmincon` |

In R2026b+, `linprog` and `intlinprog` no longer return exitflag `3` (the algorithms that returned it were removed) — do not write handling code for it.

Problem-based `solve` returns `exitflag` as an enumeration (e.g., `NoFeasiblePointFound`). Compare numerically (`exitflag < 0`) or convert first (`string(exitflag) == "NoFeasiblePointFound"`) — comparing the enumeration directly to a string errors.

### Zero Exitflag (Limit Reached)

| Exitflag | Meaning |
|----------|---------|
| `0` | Maximum iterations or function evaluations reached without convergence |

**Action:** Check if solution is "good enough" despite not converging. If not, increase `MaxIterations` or `MaxFunctionEvaluations`.

### Negative Exitflags (Failure)

| Exitflag | Meaning | Common Causes |
|----------|---------|---------------|
| `-1` | Solver stopped by output function or plot function | User-defined `OutputFcn` returned `stop = true` |
| `-2` | No feasible point found | Infeasible constraints, inconsistent bounds |
| `-3` | Problem is unbounded | Objective decreases without bound; missing constraints |
| `-5` | Hessian not positive definite (for `quadprog`) | Problem is not convex; check formulation |

**Solver-specific negative exitflags:**
- `intlinprog`: `-2` = no feasible point, `-3` = root LP unbounded, `-9` = solver lost feasibility (usually an ill-conditioned `A` or `Aeq`; rescale or reformulate the constraints). A time or node limit gives `2` if an integer feasible point was found, `0` if not
- `surrogateopt`: `-1` = output function stop, `-2` = no feasible point (including `lb > ub`). Time and evaluation limits give `0`
- `particleswarm`: `-1` = output function stop, `-2` = bounds inconsistent, `-3` = `ObjectiveLimit` reached, `-4` = `MaxStallTime` reached, `-5` = `MaxTime` reached. Stalling for `MaxStallIterations` gives `1`

## Key Output Metrics

### All Solvers
- `output.message` — Human-readable termination message (always print this!)
- Function evaluations — `output.funcCount` for Optimization Toolbox solvers; `output.funccount` (lowercase) for Global Optimization Toolbox solvers
- Iterations — `output.iterations` for most solvers; `output.generations` for `ga`/`gamultiobj`; `surrogateopt` reports neither

Field names differ per solver. Guard with `isfield(output, name)` or list them with `fieldnames(output)` before reading a field.

### Gradient-Based Solvers (`fmincon`, `fminunc`, `lsqnonlin`, etc.)
- `output.firstorderopt` — First-order optimality measure (should be < `OptimalityTolerance`, typically 1e-6)
- `output.constrviolation` — Maximum constraint violation (should be < `ConstraintTolerance`, typically 1e-6)
- `output.stepsize` — Size of final step
- `output.algorithm` — Algorithm used (e.g., `'interior-point'`, `'sqp'`)

**Validation pattern:**
```matlab
if output.firstorderopt > 1e-3
    warning('First-order optimality is large (%.3e) — may not have converged to local minimum.\n', output.firstorderopt);
end
if output.constrviolation > 1e-6
    warning('Constraint violation is %.3e — solution may be infeasible.\n', output.constrviolation);
end
```

### Derivative-Free Solvers

**`patternsearch`:**
- `output.meshsize` — Final mesh size (smaller = more refined search)
- `output.pollmethod` — Poll method used

**`surrogateopt`:**
- `output.elapsedtime` — Total time elapsed
- `output.funccount` — Function evaluations (important for expensive functions)
- `output.rngstate` — RNG state for reproducibility

**`ga`:**
- `output.generations` — Number of generations
- `output.maxconstraint` — Maximum constraint violation
- No stall-count field — `exitflag` and `output.message` state whether the run stopped on stall, generation, or time limits

**`particleswarm`:**
- `output.iterations` — Number of iterations
- No stall-count field — use `exitflag` and `output.message`

**Multiobjective (`paretosearch`, `gamultiobj`):**
- `output.spread` — Spread of the Pareto set (lower = more evenly distributed)
- `output.averagedistance` — Average distance between neighboring Pareto points
- `output.volume` (`paretosearch`) or `output.generations` (`gamultiobj`)
- `output.maxconstraint` — Maximum constraint violation
- Problem-based: `fval` is `nObjectives`-by-`nPoints`, and `sol` is an `OptimizationValues` object with one column per Pareto point (`sol.x` is `nVars`-by-`nPoints` for a vector variable)

**Validation pattern:**
```matlab
% For patternsearch
if output.meshsize > 1e-3
    warning('Mesh size is still large (%.3e) — may not be converged. Consider tightening MeshTolerance.\n', output.meshsize);
end

% For ga (exitflag 0). Do not compare against options.MaxGenerations — its
% default is the text '100*numberOfVariables', so a numeric comparison is silently wrong.
if contains(output.message, "MaxGenerations")
    warning('ga hit MaxGenerations — may not be converged. Try increasing MaxGenerations or PopulationSize.');
end

% For paretosearch/gamultiobj (problem-based)
fprintf('Pareto points: %d, spread %.3f, average distance %.3f\n', ...
    size(fval, 2), output.spread, output.averagedistance);
```

## Constraint Evaluation

### Problem-Based

Use `issatisfied()` to check overall constraint satisfaction and identify violations:
```matlab
[allsat, sat] = issatisfied(prob, sol);
if ~allsat
    % sat contains logical satisfaction status for each constraint
    disp('Constraint satisfaction status:');
    disp(sat);
end
```

Use `evaluate(prob, sol)` to quantify violations. It returns the objective and every named constraint in one call: inequalities are positive when violated (negative values are slack), and equalities are `|lhs - rhs|`. Variable bounds are not included; `issatisfied` covers them.
```matlab
val = evaluate(prob, sol);
conNames = fieldnames(prob.Constraints);
for i = 1:numel(conNames)
    viol = max([val.(conNames{i})(:); 0]);
    if viol > 1e-6
        fprintf('Constraint "%s" violated by %.3e\n', conNames{i}, viol);
    end
end

constraintValue = val.myConstraint;   % one named constraint
```

### Solver-Based

Evaluate constraint functions directly at the solution:
```matlab
% Nonlinear constraints
[c, ceq] = nonlcon(x);
ineq_violation = max([c; 0]);  % should be <= 0
eq_violation = max(abs(ceq));  % should be == 0

fprintf('Max inequality violation: %.3e\n', ineq_violation);
fprintf('Max equality violation: %.3e\n', eq_violation);

% Linear constraints
Ax_violation = max(A*x - b);
Aeqx_violation = max(abs(Aeq*x - beq));

% Bounds
lb_violation = max(lb - x);
ub_violation = max(x - ub);
```

## Comprehensive Validation Pattern

For detailed reporting beyond the basic `exitflag` and `fval` checks (see SKILL.md §3.1):
```matlab
fprintf('=== Optimization Results ===\n');
fprintf('Exitflag: %d (%s)\n', exitflag, output.message);
fprintf('Objective: %.6f\n', fval);
if isfield(output, 'iterations')
    fprintf('Iterations: %d\n', output.iterations);
end
if isfield(output, 'funcCount')
    fprintf('Function evals: %d\n', output.funcCount);
elseif isfield(output, 'funccount')   % Global Optimization Toolbox solvers
    fprintf('Function evals: %d\n', output.funccount);
end

if isfield(output, 'firstorderopt')
    fprintf('First-order optimality: %.3e\n', output.firstorderopt);
end
if isfield(output, 'constrviolation')
    fprintf('Constraint violation: %.3e\n', output.constrviolation);
end

% Problem-based constraint check
if exist('prob', 'var') && exist('sol', 'var')
    [allsat, ~] = issatisfied(prob, sol);
    fprintf('All constraints satisfied: %s\n', string(allsat));
end
```

## When to Skip Optimality Checks

For derivative-free solvers, **do not check `firstorderopt`** — it is not computed. Instead:
- `patternsearch`: check `output.meshsize`
- `surrogateopt`: check `output.funccount` and consider if more evaluations are needed
- `ga`, `particleswarm`: check `exitflag` and `output.message` (there is no stall-count field)
- `paretosearch`, `gamultiobj`: check `output.spread` and the number of Pareto points

These solvers use different convergence criteria that are problem-specific.

----
Copyright 2026 The MathWorks, Inc.
----

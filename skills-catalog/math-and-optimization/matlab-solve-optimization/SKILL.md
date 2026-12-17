---
name: matlab-solve-optimization
description: >-
  Use when writing, solving, or debugging MATLAB optimization code — formulating
  problems (optimproblem, optimvar, fcn2optimexpr), selecting and configuring
  solvers (fmincon, linprog, quadprog, intlinprog, lsqnonlin, ga, surrogateopt,
  optimoptions), or validating results (exitflag, convergence, constraint
  violations). Also use when a task needs a numerical optimizer even if no
  solver is named, and load it before writing the first solver call. Also use
  when asked to implement or hand-code an optimization algorithm (gradient
  descent, Newton's method, Nelder-Mead, genetic algorithm, particle swarm,
  simulated annealing, simplex, branch and bound) — check for a built-in solver
  first. Covers problem-based and solver-based approaches, solver tuning, and
  solution verification.
license: "https://www.mathworks.com/content/dam/mathworks/license/pmrl/license.md"
metadata:
  author: MathWorks
  version: "1.2"
---

# MATLAB Optimization Workflow

Guide the full optimization lifecycle: classify the problem, formulate it, select and configure a solver, and validate the results.

> **Hard rule — supplied gradients.** If existing code supplies analytic gradients (`SpecifyObjectiveGradient=true` or `SpecifyConstraintGradient=true`), run `checkGradients` on them **before** you solve, extend, refactor, scale up, or reuse that code — even when the task is "just" to extend it and the code is said to work. A wrong gradient fails silently: fmincon still stops with "Local minimum possible" (exitflag 2) at a non-optimal point. If the check fails, fix the gradient (or switch to the problem-based approach, where automatic differentiation computes it) before doing anything else, and report it to the user.

## When to Use

- User is defining an optimization problem in MATLAB (variables, objectives, constraints)
- User asks about `optimproblem`, `optimvar`, `optimconstr`, `optimexpr`, or `fcn2optimexpr`
- User is selecting or configuring a solver (`optimoptions`, algorithm choice, tuning)
- User is interpreting results, debugging convergence, or checking exitflags
- User is deciding between problem-based and solver-based approaches
- User is writing optimization code with for-loops over decision variables or constraints
- User asks to implement an optimization algorithm (GA, PSO, simulated annealing, gradient descent, simplex, ...), or existing code contains a hand-written solver loop

## When NOT to Use

- User is asking to solve a problem that doesn't require numerical optimization solvers (e.g., finding the minimum value in an array or table)
- User is working with non-optimization MATLAB code (data analysis, plotting, signal processing)
- User is using a third-party optimization toolbox (not MathWorks)
- User is solving symbolic equations with `solve(eqns, vars)` (use `matlab-use-symbolic-math`), ODE systems, or linear system solves (`A\b`)
- User is setting up or solving a finite element model in PDE Toolbox (use `matlab-solve-pde`). To optimize a design that such a model evaluates, use both skills

---

## Stage 1: Classify & Formulate

### 1.1 Classify the Problem

Before formulating, identify the problem class — it determines which solver to use, what guarantee you can promise (global vs local), and whether a domain-specific tool should replace the generic path.

See [references/classify.md](references/classify.md) for the class→solver→guarantee table, convexity quick-checks, and "hidden easier class" heuristics. Key actions:
- Check if a purpose-built domain tool exists before falling back to `optimproblem`
- Watch for hidden easier classes (sum-of-squares disguised as NLP, linear structure missed)
- For QPs, check `eig(H)` — nonconvex QPs cannot use `quadprog` reliably
- Watch for hidden nonsmoothness: `max`, `min`, `abs`, `sort`, `if`/branching, or norms other than squared-2-norm

### 1.2 Choose Approach

**Use problem-based by default** for readable definitions, N-D modeling, and every LP, QP, conic, and mixed-integer problem (unless coefficients are already in matrix-vector form). Problem-based provides automatic differentiation and is less error-prone.

Even when AD is blocked (e.g., `ode45` in the objective), `fcn2optimexpr` can still wrap the function as a black-box — problem-based remains useful.

Only fall back to solver-based when one of these applies:

| Use solver-based when... | Reason |
|---|---|
| Trivial mapping to solver API — one vector `x`, pre-coded objective with exact gradients/Hessian | No benefit from abstraction; solver-based is direct |
| Overhead of building problem-based expressions dominates computation | Avoid tracing/transformation overhead |
| Need a solver feature problem-based doesn't expose (`CheckpointFile`, exact Hessians, custom `OutputFcn`) | Only available via solver-based calls |
| C code generation for embedded deployment is required | Problem-based does not support codegen |

**Converting between approaches:** `prob2struct(prob)` converts problem-based to solver-based form for deployment or performance.

**References:**
- Problem-based: [references/problem-based-guide.md](references/problem-based-guide.md)
- Solver-based (class→solver mapping): [references/classify.md](references/classify.md)

### 1.3 Formulate the Problem

**Problem-based canonical template:**

```matlab
% 1. Define decision variables
x = optimvar("x", N, LowerBound=lb, UpperBound=ub);

% 2. Create problem
prob = optimproblem("Objective", sum(x,"all"));

% 3. Add constraints
prob.Constraints.linear = A*x <= b;
prob.Constraints.nonlinear = fcn2optimexpr(@myNonlinFcn, x) <= rhs;

% 4. Set initial guess (must be struct with field names matching optimvar names)
x0.x = initialValues;

% 5. Solve
[sol, fval, exitflag, output] = solve(prob, x0);
```

**Solver-based key differences:**
- Initial guess is a **numeric vector**, not a struct
- You manage variable indexing manually (flat vector `x`)
- Supply gradients manually for best performance (`SpecifyObjectiveGradient=true`)
- Linear/quadratic solvers require explicit coefficient matrices

### 1.4 Validate at the Start Point

Before calling any solver, evaluate the objective and constraints at `x0` to catch sign/size/NaN errors early:

```matlab
% Problem-based: objective and every named constraint in one call
val0 = evaluate(prob, x0);
fval0 = val0.Objective;
assert(isfinite(fval0), 'Objective is not finite at x0');
conNames = fieldnames(prob.Constraints);
for i = 1:numel(conNames)
    viol0 = max([val0.(conNames{i})(:); 0]);   % > 0 means violated
    fprintf('Max violation of "%s" at x0: %.3e\n', conNames{i}, viol0);
end
```

`evaluate(prob, pt)` reports inequalities as positive when violated (negative values are slack) and equalities as `|lhs - rhs|`. It does not cover variable bounds; `issatisfied(prob, x0)` does.

For solver-based, call `fun(x0)` and `nonlcon(x0)` directly and confirm finite, correctly-sized outputs. If gradients are supplied, run `checkGradients` at this point.

---

## Stage 2: Select & Configure Solver

**Use a built-in solver before writing one.** Before hand-coding any optimization algorithm (gradient descent, Newton, GA, particle swarm, simulated annealing, simplex, branch and bound, Nelder-Mead), run `detect_matlab_toolboxes` and map the algorithm to a MathWorks solver — see [references/builtin-vs-custom.md](references/builtin-vs-custom.md). Propose that solver with default options, adding only the options that cover customization needs the user stated (`OutputFcn`, custom `ga` operators, `HybridFcn`, initial points). `fminsearch`, `fminbnd`, and `fzero` ship with MATLAB, so they need no toolbox. Write the algorithm only if the user wants the algorithm itself (learning, teaching, research), it has no MathWorks equivalent, or the required product is not installed — then mention the built-in alternative once and do what was asked.

### 2.1 Select the Narrowest Solver

Choose the **narrowest solver that matches the problem structure.** Do not default to `fmincon` or heuristic global solvers when a more specific solver applies.

Key selection rules:
- Always prefer: `linprog` > `quadprog` > `coneprog` > `lsqlin` > `lsqnonlin` > `fmincon` > global solvers
- Always prefer `fminunc` over `fminsearch` when Optimization Toolbox is installed
- Always prefer `lsqnonlin`/`lsqcurvefit` over `fmincon` for least-squares problems
- Always prefer `lsqlin` over `lsqnonlin` for linear least-squares with bounds or linear constraints
- Use `patternsearch` when gradients are unavailable/unreliable AND the problem is not extremely expensive
- Use `surrogateopt` when each evaluation takes >15-20 seconds
- For nearly linear MIPs, linearize and use `intlinprog` rather than calling Global Optimization solvers
- For unit commitment / binary operating modes, keep mixed-integer with `intlinprog`

See [references/classify.md](references/classify.md) for the full class→solver table.

### 2.2 Start with Default Options

**Call the solver with its default options first.** The defaults (algorithm, tolerances, iteration and evaluation limits, population sizes) suit most problems, and every changed option is one more thing to justify and maintain. Set an option only when:
- The user asked for it (algorithm, time limit, parallel, plots, iteration log)
- The problem requires it — for example `SpecifyObjectiveGradient=true` when a solver-based objective returns its gradient, `UseParallel` for expensive evaluations (§2.5), or `HessianApproximation="lbfgs"` for `fmincon`/`fminunc` with thousands of variables and no Hessian supplied (the default dense BFGS stores an n-by-n matrix — see [references/solver-tuning.md](references/solver-tuning.md))
- A previous run showed a symptom the option fixes — see §3.3 and [references/improving-results.md](references/improving-results.md)

`Display="off"` or `"final"` to quiet scripted output is fine. Do NOT pre-emptively set `Algorithm`, tolerances, `MaxIterations`/`MaxFunctionEvaluations`, `FiniteDifferenceType`, `PopulationSize`, or `SwarmSize` "to be safe". When you do set an option, add a comment saying why.

### 2.3 Verify Options — Never Guess

**ALWAYS verify that solver options are valid before using them.** Options change across MATLAB releases and hallucinated options cause runtime errors.

```matlab
% Verify options for a solver
opts = optimoptions('solvername')
```

Run `optimoptions('solvername')` to see all valid options for the user's installed version before writing options code.

### 2.4 Verify Gradients (if supplied)

If analytic gradients are supplied (`SpecifyObjectiveGradient=true`), verify them before solving:

```matlab
[valid, err] = checkGradients(@myObjective, x0, Display="on");
```

For constraint gradients: `checkGradients(@myConstraints, x0, IsConstraint=true)`.

### 2.5 Parallelize (if expensive)

If the solver supports `UseParallel` and Parallel Computing Toolbox is available:

```matlab
ver('parallel')  % Check for PCT
% R2026b+: "auto" uses a pool if available, otherwise runs serially
options = optimoptions('solvername', UseParallel="auto");
% Before R2026b: UseParallel=true
```

In R2026b+, use `"off"`, `"auto"`, or `"on"` — logical `true`/`false` is not recommended. Use `"on"` only when the run should error if no parallel pool is available.

Solvers supporting `UseParallel`: `fmincon`, `fminunc`, `lsqnonlin`, `lsqcurvefit`, `patternsearch`, `surrogateopt`, `ga`, `particleswarm`, `paretosearch`, `gamultiobj`.

Do NOT suggest `UseParallel` for: `quadprog`, `intlinprog`, `fminsearch`, `linprog`, `lsqlin`.

### 2.6 Performance (after correctness)

If the solve is correct but too slow, see [references/performance-levers.md](references/performance-levers.md). Key levers: analytic gradients, sparsity patterns, warm starting, code generation. Apply only after Stage 3 confirms correctness — re-validate after any performance change.

**Reference:** [references/solver-tuning.md](references/solver-tuning.md) for per-solver algorithm and tuning guidance.

---

## Stage 3: Validate Results

### 3.1 Basic Validation (Always Include)

**Capture and check the objective value (`fval`) and `exitflag` from every solver call** — the main solve and also initial-guess fits, comparison or sensitivity solves, solves inside loops (bootstrap, parameter sweeps), and `MultiStart`/`GlobalSearch` runs. Do not write `x = solver(...)` or put `~` in the `fval` or `exitflag` position.

| Solver | Outputs | Second output |
|---|---|---|
| Problem-based `solve`, `fmincon`, `fminunc`, `fminsearch`, `fminbnd`, `linprog`, `intlinprog`, `quadprog`, `coneprog`, Global Optimization solvers, `run(ms, ...)` | `[x, fval, exitflag, output, ...]` | Objective value |
| `lsqnonlin`, `lsqcurvefit`, `lsqlin`, `lsqnonneg` | `[x, resnorm, residual, exitflag, output, ...]` | Sum of squared residuals — **`exitflag` is the 4th output** |
| `fsolve`, `fzero` | `[x, fval, exitflag, output, ...]` | Equation residual — should be near zero |

**Every time solver-calling code is written, check the outputs in this order:**

```matlab
[sol, fval, exitflag, output] = solve(prob, x0);

% 1. Exit flag: decide whether the result can be used
if exitflag > 0
    fprintf('Converged (exitflag %d): %s\n', exitflag, output.message);
elseif exitflag == 0
    warning('Stopped on an iteration, evaluation, or time limit, so the result is not converged: %s', output.message);
else
    warning('Solver failed (exitflag %d), so the result is not a solution: %s', exitflag, output.message);
end

% 2. Objective value: present, finite, and plausible
if exitflag >= 0
    assert(~isempty(fval) && all(isfinite(fval), "all"), 'Objective value is empty or not finite');
    fprintf('Objective value: %.6g (at x0: %.6g)\n', fval, fval0);   % fval0 from Stage 1.4
end

% 3. Key metrics
if isfield(output, 'iterations')   % ga/gamultiobj report generations; surrogateopt neither
    fprintf('Iterations: %d\n', output.iterations);
end
if isfield(output, 'constrviolation')
    fprintf('Constraint violation: %.3e\n', output.constrviolation);
end
```

Act on what the checks show — printing them is not enough:
- **`exitflag < 0`:** `x` and `fval` are not a solution (`linprog` and `intlinprog` return them empty). Do not report them as the answer; tell the user the solve failed and go to §3.3.
- **`exitflag == 0`:** the solver stopped on a limit. If it was still improving, restart from the returned point or raise the limit — a symptom-driven option change (§2.2). Otherwise go to §3.3. Never present a limit-stopped result as the optimum without saying so.
- **`fval`:** must be finite and plausible — for a minimization from a feasible `x0`, no worse than the objective at `x0`; the right sign and magnitude for the application; near zero for `fsolve`/`fzero` (check `norm(fval)`).
- **Loops and multiple solves:** record every `exitflag`, report how many runs failed, and exclude failed runs from averages or bootstrap statistics.

For multiobjective solves, `fval` is `nObjectives`-by-`nPoints` — report the Pareto set size and spread instead of a single objective value (see validation-checklist.md).

See [references/validation-checklist.md](references/validation-checklist.md) for detailed exitflag meanings per solver.

### 3.2 Extended Validation

**Constraint violations (problem-based):**
```matlab
[allsat, sat] = issatisfied(prob, sol);   % also checks variable bounds
if ~allsat
    val = evaluate(prob, sol);
    conNames = fieldnames(prob.Constraints);
    for i = 1:numel(conNames)
        viol = max([val.(conNames{i})(:); 0]);
        if viol > 0
            fprintf('Constraint "%s" violated by %.3e\n', conNames{i}, viol);
        end
    end
end
```

**Optimality conditions (gradient-based solvers only — skip for `patternsearch`, `ga`, `particleswarm`, `surrogateopt`):**
```matlab
if isfield(output, 'firstorderopt')
    fprintf('First-order optimality: %.6e\n', output.firstorderopt);
    if output.firstorderopt > 1e-3
        warning('First-order optimality measure is large — solution may not be optimal.\n');
    end
end
```

### 3.3 Debugging Failed or Poor Solutions

When `exitflag <= 0` or convergence is poor, follow the improving-results checklist in [references/improving-results.md](references/improving-results.md):

1. **Check formulation** — constraints feasible? bounds consistent? objective well-defined at x0? For a reported infeasibility in a problem with linear constraints or bounds, use `findiis` (R2026b+) to find the conflicting subset — see improving-results.md §1
2. **Check scaling** — scale variables to O(1); rescale if objective/constraints differ by orders of magnitude; use `FiniteDifferenceType='central'` if finite-difference gradients are inaccurate
3. **Try different algorithms and options** — only after steps 1–2, and one change per observed symptom: `options.Algorithm`, raise `MaxIterations`/`MaxFunctionEvaluations` only if the solver stopped on a limit while still improving, adjust tolerances, set `HybridFcn` for heuristic solvers
4. **Try different initial points** — `MultiStart`, `GlobalSearch`, or `surrogateopt`/`ga` for global optimization

**Debug discipline:**
- **Smallest-first.** Shrink to 2-3 variables. A bug in a toy problem is minutes; at full scale is hours.
- **One change at a time, justified by a symptom.**
- **Stop-and-ask budget.** Stop coding and talk to the user when: >3 rounds with no improvement, >2 option tweaks that don't move diagnostics, or you can't get a finite objective at x0 even on a toy problem.

### 3.4 Application-Specific Visualization

| Problem Domain | Suggested Plots |
|---|---|
| Optimal control / navigation | State trajectories vs time, control input profiles, phase portraits |
| Scheduling / assignment | Gantt charts, resource utilization over time |
| Design optimization | Contour plots with optimum marked, sensitivity plots |
| Parameter estimation / fitting | Residual plots, fitted surface vs data |
| Portfolio / allocation | Bar charts of allocations, efficient frontier plots |

---

## Gotchas

### Formulation
1. **Initial guess must be a struct** with field names matching `optimvar` names exactly. NOT a flat vector.
2. **Do NOT set `SpecifyObjectiveGradient` or `SpecifyConstraintGradient`** in options for problem-based — AD manages gradients internally.
3. **Use N-D `optimvar` for multi-dimensional problems.** Do NOT create scalar variables in a loop.
4. **Preallocate constraint arrays with `optimconstr(N)`.** Do NOT concatenate in a loop.
5. **Call `fcn2optimexpr` ONCE per function, not inside loops.** See [references/fcn2optimexpr-guide.md](references/fcn2optimexpr-guide.md).
6. **Use `"like"` for preallocation inside traced functions** to preserve AD type: `zeros(n,1,"like",x)`.

### Solver Configuration
7. **Never guess option names from memory.** Always verify with `optimoptions('solvername')`.
8. **Do NOT tighten `MeshTolerance` for `patternsearch`** too much.
9. **Do NOT set `AbsoluteGapTolerance`/`RelativeGapTolerance` high for `intlinprog`** for early stopping — use time/node limits.
10. **Leave tolerances, limits, and `Algorithm` at their defaults** unless the user asks or a run shows a symptom. Tightening tolerances "for accuracy" mostly adds iterations; it does not fix a poor formulation or scaling. If a tolerance must change, keep it well above machine epsilon (no tighter than about `1e-10`).
11. **In R2026b+, `UseParallel` reads back as a string** (`"off"`, `"auto"`, `"on"`), even when set with `true`. Do NOT use it in a logical test (`if opts.UseParallel` errors) — compare with `opts.UseParallel ~= "off"`.
12. **In R2026b+, `MaxTime` reads back as a `duration`**, even when set with a number. Compare against `seconds(...)`, not a bare number — `opts.MaxTime > 10` does not mean 10 seconds.

### Validation
13. **`output.constrviolation` does not exist for unconstrained solvers.** Always check with `isfield`.
14. **Do NOT check `output.firstorderopt` for derivative-free solvers.** Output fields differ per solver — `output.meshsize` exists only for `patternsearch`; `paretosearch`/`gamultiobj` report `spread` and `averagedistance`; `ga`/`particleswarm` have no stall field (rely on `exitflag` and `output.message`). Guard with `isfield`, or list fields with `fieldnames(output)`, before reading one.
15. **Check a whole problem with `evaluate(prob, x)` and `issatisfied(prob, x)`, not `infeasibility`.** `infeasibility` takes one constraint; `infeasibility(prob, x)` and `infeasibility(prob.Constraints, x)` error. `evaluate(prob, x)` returns the objective and every named constraint in one call; `issatisfied` also checks variable bounds.
16. **For `fmincon` with `exitflag <= 0`, check `output.bestfeasible`.** Use it as a starting point for a new solve.
17. **Problem-based `exitflag` is an enumeration, not a string.** `exitflag == "NoFeasiblePointFound"` errors — use `exitflag < 0` or `string(exitflag) == "NoFeasiblePointFound"`.
18. **Problem-based `MultiStart`: call `solve(prob, x0, ms, ...)`, not `run(ms, prob, ...)`** (errors). The local minima are in `output.local.sol` (`.Objective`, `.x`); the 5th output is the Lagrange multipliers. For curve fitting, solve once from a data-informed start before adding MultiStart.
19. **Do not hand-code a solver the user already has.** Check installed products first; replace hand-written GA/PSO/annealing/gradient loops with the matching solver unless the user explicitly wants the algorithm itself.
20. **Never drop `fval` or `exitflag`.** Request them from every solver call (including helper, comparison, and loop solves), check `exitflag` before using `x` or `fval`, and remember that for `lsqnonlin`/`lsqcurvefit`/`lsqlin`/`lsqnonneg` the second output is `resnorm` and `exitflag` is the 4th output.
21. **Never trust supplied gradients unchecked.** Run `checkGradients` on existing analytic gradients before extending or reusing the code. Exitflag 2 ("Local minimum possible") from code with supplied gradients is a red flag for a gradient error.

## Conventions

- Default to problem-based unless a specific blocker applies.
- When vectorization is possible, always prefer it over loops.
- When wrapping complex logic in `fcn2optimexpr`, encapsulate in a single helper function rather than calling inside a loop.
- Always show the initial guess setup.
- Mark code blocks as **templates** when they depend on user-supplied functions.
- When suggesting tuning options, explain the trade-off (speed vs accuracy).
- Call solvers with default options. Add an option only for a user request, a problem requirement, or an observed symptom, and comment why (§2.2).
- **Always** capture and check `fval` and `exitflag` from every solver call, and act on a zero or negative `exitflag` (§3.1).
- When debugging, start with formulation and scaling before changing algorithms.

----
Copyright 2026 The MathWorks, Inc.
----

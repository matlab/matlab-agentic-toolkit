# Built-In Solvers vs. Hand-Written Algorithms

Hand-coding an optimization algorithm that MATLAB already provides costs the user tested stopping criteria, constraint handling, meaningful exitflags, parallel evaluation, and maintenance-free code. Check what is installed (`detect_matlab_toolboxes`, or `ver`), then map the requested algorithm to a solver.

## Algorithm → solver

| Hand-coded algorithm | Use instead | Product |
|---|---|---|
| Gradient descent, steepest descent, BFGS, Newton's method | `fminunc` (unconstrained), `fmincon` (constrained) | Optimization Toolbox |
| Gauss-Newton, Levenberg-Marquardt, least-squares fitting loops | `lsqnonlin`, `lsqcurvefit` | Optimization Toolbox |
| Simplex or interior-point method for an LP | `linprog` | Optimization Toolbox |
| Branch and bound, cutting planes for a MILP | `intlinprog` | Optimization Toolbox |
| Quadratic programming, active-set methods | `quadprog` | Optimization Toolbox |
| Newton iteration for a system of equations | `fsolve` | Optimization Toolbox |
| Genetic algorithm | `ga` (integer variables via `IntCon`) | Global Optimization Toolbox |
| NSGA-II or other multiobjective evolutionary loops | `gamultiobj`, `paretosearch` | Global Optimization Toolbox |
| Same, when Global Optimization Toolbox is not installed | ε-constraint sweep with `solve`/`fmincon`, or a `fgoalattain` weight sweep (solver-tuning.md "Without Global Optimization Toolbox") | Optimization Toolbox |
| Particle swarm | `particleswarm` | Global Optimization Toolbox |
| Simulated annealing | `simulannealbnd` | Global Optimization Toolbox |
| Pattern search, compass/direct search | `patternsearch` | Global Optimization Toolbox |
| Restart loop from random start points | `MultiStart`, `GlobalSearch` | Global Optimization Toolbox |
| Surrogate or response-surface loop for expensive functions | `surrogateopt`; `bayesopt` (Statistics and Machine Learning Toolbox) | Global Optimization Toolbox |
| Nelder-Mead simplex | `fminsearch` | MATLAB |
| Golden-section search on an interval | `fminbnd` | MATLAB |
| Bisection or secant root finding | `fzero` | MATLAB |

`fminsearch`, `fminbnd`, and `fzero` ship with MATLAB, so even without any toolbox there is no reason to hand-code those algorithms.

## "I need control over X" — options that remove the reason to hand-code

| Need | Option or argument |
|---|---|
| Log progress, record history, or stop early | `OutputFcn` (all solvers above), `PlotFcn` |
| Custom GA population, crossover, mutation, or selection | `ga` options `CreationFcn`, `CrossoverFcn`, `MutationFcn`, `SelectionFcn` |
| Seed the search with known good points | `ga` `InitialPopulationMatrix`; `particleswarm` and `surrogateopt` `InitialPoints` |
| Custom annealing schedule | `simulannealbnd` options `TemperatureFcn`, `AnnealingFcn`, `AcceptanceFcn` |
| Polish a heuristic result with a local solver | `HybridFcn` (`ga`, `particleswarm`, `simulannealbnd`) |
| Use my own gradient or Hessian | `SpecifyObjectiveGradient`, `SpecifyConstraintGradient`, `HessianFcn` (`fminunc`, `fmincon`) |
| Evaluate a whole population at once | `UseVectorized=true` (`ga`, `particleswarm`, `patternsearch`) |
| Integer variables in a heuristic | `ga`, `surrogateopt` with `IntCon`; `intlinprog` if the model is linear |

Set only the options for needs the user actually stated; leave everything else (population size, generations, tolerances) at its default. Verify option names with `optimoptions('solvername')` before using them.

## When writing the algorithm is the right answer

Write the algorithm the user asked for, after mentioning the built-in alternative once, when:
- The user wants to learn, teach, or study the algorithm itself (coursework, research on the method)
- The algorithm is not available (for example a published metaheuristic with no MathWorks equivalent)
- The required product is not installed or licensed — say which product provides the solver

Do not refuse and do not repeat the recommendation. When it helps, validate the hand-written result against the built-in solver on the same problem.

## Recognizing a hand-written solver in existing code

Signs: a `while`/`for` loop that updates `x` with a step along a gradient; arrays of candidate solutions updated with crossover, mutation, or velocity terms; a temperature variable that decreases each iteration; manual line searches or stopping tests on `norm(grad)`. When the user asks to speed up, fix, or extend such code, propose replacing the loop with the matching solver, keep the user's objective and constraint functions, and compare the result with the original.

----
Copyright 2026 The MathWorks, Inc.
----

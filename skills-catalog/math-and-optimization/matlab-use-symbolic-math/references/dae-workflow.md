# DAE Workflow (Differential-Algebraic Equations)

Use the toolbox DAE functions to go from a symbolic DAE to a numeric solver. Do not differentiate
constraints, eliminate variables, or derive consistent initial conditions by hand.

## Pipeline

| Step | Function | Purpose |
|------|----------|---------|
| 1 | `reduceDifferentialOrder(eqs, vars)` | First-order system (adds `Dxt(t)`, ...) — required before every step below |
| 2 | `isLowIndexDAE(eqs1, vars1)` | `true` → index ≤ 1, go to step 4 |
| 3 | `reduceDAEToODE(eqs1, vars1)` | Implicit ODEs + hidden constraints (preferred for position constraints) |
| 3' | `reduceDAEIndex(eqs1, vars1)` (+ `reduceRedundancies`) | Index-1 DAE for `daeFunction` + `ode15i` |
| 4 | `massMatrixForm(odes, vars1)` + `odeFunction(M, vars1)`, `odeFunction(F, vars1)` | `M(t,Y)*Y' = F(t,Y)` handles for `ode15s` |
| 4' | `daeFunction(eqs, vars, params...)` | `F(t,Y,Y')` handle for `ode15i` |
| 5 | `decic(...)` | Consistent `y0`, `yp0` |
| 6 | `ode15s` with `'Mass'`, `'InitialSlope'` — or `ode15i` | Integrate |

## Pattern: Cartesian Pendulum (Index 3) with Mass-Matrix Solver

```matlab
syms x(t) y(t) T(t)
m = 1; L = 1; gr = 9.81;
eqs = [m*diff(x, 2) == -T*x/L;
       m*diff(y, 2) == -T*y/L - m*gr;
       x^2 + y^2 == L^2];
vars = [x; y; T];
[eqs1, vars1] = reduceDifferentialOrder(eqs, vars);   % adds Dxt(t), Dyt(t)
isLowIndexDAE(eqs1, vars1)                             % false -> high index
[odes, constraints] = reduceDAEToODE(eqs1, vars1);    % implicit ODEs + hidden constraints
[M, F] = massMatrixForm(odes, vars1);                 % M(t,Y)*Y' = F(t,Y)
Mf = odeFunction(M, vars1);                           % expressions only, no ==
Ff = odeFunction(F, vars1);
names = string(vars1);                                % index states by name, order is not the input order
y0est = zeros(numel(vars1), 1);
y0est(names == "x(t)") = L*sin(pi/6);
y0est(names == "y(t)") = -L*cos(pi/6);
fixed = double(names == "x(t)" | names == "Dxt(t)");  % #zeros must equal #constraints (3)
[y0, yp0] = decic(odes, vars1, constraints, 0, y0est, fixed);
opt = odeset('Mass', Mf, 'InitialSlope', yp0, 'RelTol', 1e-8, 'AbsTol', 1e-8);
[tSol, ySol] = ode15s(Ff, [0 5], y0, opt);           % x(5) = -0.47770
```

Symbolic parameters: either `subs` numbers in before step 4, or declare them —
`odeFunction(F, vars1, k)` / `daeFunction(eqs, vars, k)` add them as trailing inputs.

## Pitfalls and the Errors They Produce

| Mistake | Error / symptom | Fix |
|---------|-----------------|-----|
| Second derivatives passed to `isLowIndexDAE`, `reduceDAEIndex`, `massMatrixForm`, ... | `First-order system expected. Found higher-order derivative of variable.` | `reduceDifferentialOrder` first |
| Equations (`==`) passed to `odeFunction` | `Expressions expected.` | Pass `M`/`F` from `massMatrixForm` or right-hand sides; `daeFunction` does accept `==` |
| Symbol neither in `vars` nor declared | `Found symbolic object 'k' in DAEs. Only variables and declared parameters can be symbolic.` | Pass it as a parameter or `subs` a number |
| Wrong number of fixed values in `decic` | `Number of zero entries in sixth argument must coincide with number of constraints given by third argument.` | Fix exactly `numel(vars1) - numel(constraints)` entries |
| `#equations ~= #variables` for `daeFunction` / `reduceDAEIndex` | `Expecting as many equations as variables.` | Check the system after `reduceDifferentialOrder` |
| `reduceDAEIndex` + `ode15i` on a mechanical position constraint | `ode15i` warns `Unable to meet integration tolerances ...` when a dummy-derivative state passes zero (pendulum: at t ≈ 0.5 s); result is wrong | Use `reduceDAEToODE` + `massMatrixForm` + `ode15s` (pattern above) |
| Asserting the position constraint to near machine precision after `reduceDAEToODE` | Self-check fails although the result is right: the ODE carries only differentiated constraints, so `x^2+y^2-L^2` drifts (pendulum, `RelTol`/`AbsTol` 1e-6 / 1e-8 / 1e-10: max 7.8e-4 / 2.3e-6 / 5.9e-7) | Print the drift instead of asserting it; it shrinks with tighter tolerances but stays well above them |
| Hand-computed initial tension/velocities | Silent inconsistency → solver failure or drift | `decic` |

----

Copyright 2026 The MathWorks, Inc.

----

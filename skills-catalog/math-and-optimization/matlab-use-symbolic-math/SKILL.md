---
name: matlab-use-symbolic-math
description: >
  Generate correct MATLAB code using the Symbolic Math Toolbox. Use when the user
  asks for symbolic computations, analytical solutions, symbolic differentiation/integration,
  equation solving, or converting symbolic results to numeric MATLAB functions. Also use
  when converting differential equations to transfer functions or state-space form, solving
  differential-algebraic equations (DAEs) or recurrence relations, extracting
  PDE coefficients (pdeCoefficients), symbolic-to-C code generation (matlabFunction + codegen),
  symbolic matrix variables (symmatrix), physical units and constants (symunit, newUnit),
  rewriting/combining algebraic expressions (rewrite, combine), or targeted pattern
  substitution (subs with Wildcards and Condition).
license: https://www.mathworks.com/content/dam/mathworks/license/pmrl/license.md
metadata:
  author: MathWorks
  version: "1.1"
---

# MATLAB Symbolic Math Toolbox

## When to Use This Skill

- Creating or manipulating symbolic variables, expressions, and functions
- Performing symbolic differentiation, integration, limits, or summation
- Simplifying, factoring, expanding, or collecting symbolic expressions
- Computing Laplace, Fourier, or Z-transforms and their inverses
- Deriving transfer functions or state-space equations from differential equations
- Displaying or plotting symbolic expressions
- Using variable precision arithmetic (VPA)
- Generating MATLAB functions from symbolic expressions
- Extracting PDE coefficients for use with PDE Toolbox
- Converting symbolic expressions to C code with `matlabFunction` and a basic `codegen` call
- Matrix-level (atomic, textbook-style) symbolic linear algebra with `symmatrix`
- Using physical units or constants in symbolic computations with `symunit`
- Rewriting or combining algebraic expressions into specific forms

## When NOT to Use This Skill

- Purely numeric computation with no symbolic variables (use standard MATLAB numeric functions)
- Statistics, machine learning, or data analysis on numeric datasets
- Image processing, signal processing, or other toolbox-specific workflows that don't involve symbolic math
- String manipulation or file I/O operations
- When the user explicitly asks for numeric approximations only (use `double` or numeric solvers directly)
- Numeric linear algebra (use standard MATLAB matrix operations)
- Configuring, verifying, or tuning MATLAB Coder output (`coder.config` properties, input types, SIL, codegen errors) — write the `.m` file here with `matlabFunction`, then use `matlab-generate-code`
- Estimating a transfer function or state-space model from measured data — use `matlab-identify-linear-system`
- Physics-based FEA with `femodel` — use `matlab-solve-pde`. Coefficient-form PDEs from `pdeCoefficients` stay here (`references/extract-pde-coefficients.md`)
- Numerical optimization (`fmincon`, `optimproblem`) — use `matlab-solve-optimization`; derive analytic gradients here first if needed

## Critical Rules

### 1. NEVER Pass Strings or Character Vectors to Symbolic Functions

**WRONG (`solve` with string input errors now; `dsolve` warns and will error in a future release):**
```matlab
solve('x^2 + 2*x - 3 = 0')
dsolve('Dy = -a*y')
```

**CORRECT:**
```matlab
syms x
solve(x^2 + 2*x - 3 == 0, x)

syms y(t) a
dsolve(diff(y,t) == -a*y)
```

### 2. Use `syms` for Interactive Work, `sym` for Functions and Constants

- **`syms x y z`** — Creates fresh symbolic variables and clears any prior assumptions. Use for interactive scripts and Live Scripts.
- **`x = sym('x')`** — Refers to a symbolic variable. Inherits existing assumptions. Required inside MATLAB functions (not scripts) because `syms` dynamically creates workspace variables.
- **`sym(pi)`** — Converts numeric to exact symbolic. Use for symbolic constants.
- **`sym('pi')`** — Creates a symbolic *variable named* `pi`, NOT the mathematical constant π. This is a common source of confusion.

**WRONG:**
```matlab
% Inside a function:
function result = myFunc()
    syms x          % Error or unreliable in compiled/nested functions
    result = x^2;
end

% Creating symbolic constant pi:
p = sym('pi');      % Creates variable named "pi", NOT the constant
```

**CORRECT:**
```matlab
% Inside a function:
function result = myFunc()
    x = sym('x');   % Use sym inside functions
    result = x^2;
end

% Creating symbolic constant pi:
p = sym(pi);        % Converts numeric pi to exact symbolic π
```

### 3. Assumption Management

Assumptions persist in the symbolic engine even after `clear`. This is a frequent source of subtle bugs.

```matlab
% Setting assumptions
syms x real                  % x is real (clears prior assumptions)
syms n positive integer      % n is a positive integer
assume(x > 0)                % x is positive (REPLACES all prior assumptions on x)
assumeAlso(x < 10)           % ADDS assumption: 0 < x < 10

% Checking assumptions
assumptions(x)               % Shows assumptions on x
assumptions                  % Shows ALL assumptions in workspace

% Clearing assumptions — two correct ways:
syms x                       % Recreate with syms: clears assumptions
assume(x, 'clear')           % Explicitly clear assumptions on x
reset(symengine)             % Nuclear option: clears EVERYTHING
```

**Best Practice:** Use `syms x` to clear assumptions (it resets the variable fresh). Use `assume(x, 'clear')` when you need to reset a specific variable mid-script. The MATLAB `clear` command only removes workspace variables — it has no effect on the symbolic engine's assumption store.

### 4. `subs` Does Not Modify In-Place

The `subs` function returns a new expression. It does NOT modify the original.

**WRONG:**
```matlab
syms x
f = x^2 + 3*x;
subs(f, x, 2);         % Result is discarded!
disp(f)                % Still x^2 + 3*x
```

**CORRECT:**
```matlab
syms x
f = x^2 + 3*x;
f_val = subs(f, x, 2);    % Assign the result
% or: f = subs(f, x, 2);  % Overwrite f
```

### 5. Do Not Wrap Numeric Literals in `sym()` Inside Symbolic Expressions

Do not wrap every numeric literal in `sym()`.
MATLAB promotes numeric operands when an operation involves a symbolic value.
Wholly numeric subexpressions are evaluated as doubles first, which can lose
exactness. Make a constant symbolic inside such a subexpression when needed.
**When you DO need `sym()`:** Create a standalone symbolic number, or preserve
exactness in an otherwise numeric subexpression. Avoid wrapping every literal
next to a symbolic operand.

```matlab
% No symbolic variable involved — sym() IS needed:
half = sym(1)/2;                % Exact 1/2, declaring sym(1) promotes all numeric literals to symbolic
piExact = sym(pi);              % Exact π, not 3.14159...

% Numeric operands next to a symbolic value are promoted:
syms x
f = x/2 + 1/3;                 % Automatically exact: x/2 + 1/3
% The denominator is wholly numeric until pi is made symbolic:
g = exp(-x^2/2) / sqrt(2*sym(pi));  % Keep pi exact inside the denominator
```

### 6. Avoid Expression Swell — Keep Symbolic Only As Long As Needed

Symbolic results can grow explosively when a computation is carried further than
necessary. Keep expressions symbolic only while the symbolic form is the goal;
once the remaining unknowns are numeric, switch to a numeric path. Substitute
numbers early, expand late, and never build a large intermediate you are about to
discard.

Most common traps and their fixes:

```matlab
% Solve A*x = b: solve the system directly — the inverse has up to n! terms/entry.
x = A\b;                       % or linsolve(A, b); never form inv(A) for just x

% Eigenvalues of a large/parametric matrix: substitute numbers, then numeric eig.
ev = eig(double(subs(A, symvar(A), vals)));   % never root the characteristic poly symbolically

% Value of f at a large expression g: collapse g to a number, substitute last.
val = double(subs(f, x, gVal));    % gVal is numeric, not a big symbolic expression
```

For matrices with all-numeric entries, keep them numeric (do not wrap in `sym`).
For parameter sweeps, set up symbolically, convert once with `matlabFunction`,
then loop numerically. **Before working with matrices larger than 3×3, parameter
sweeps, or substituting/expanding large expressions, read
`references/avoid-expression-swell.md`** (eigenvalues across sweeps, substituting
late, expanding only when needed, decision guide).

### 7. `sympref` Settings Persist Across MATLAB Sessions

`sympref` changes (`HeavisideAtOrigin`, `FourierParameters`, `FloatingPointOutput`, ...) are saved in
the user's settings and silently change later results, even in new sessions. Save the old value and
restore it explicitly — `onCleanup` only fires when a *function* exits, not at the end of a script.

```matlab
oldH = sympref('HeavisideAtOrigin', 1);   % returns the previous value
u = heaviside(sym([-1 0 1]));             % [0, 1, 1]
sympref('HeavisideAtOrigin', oldH);       % restore before the script ends
```

Before transforms, check `sympref()` for non-default values left by earlier work
(e.g. `FourierParameters` default is `[1, -1]`).

### 8. Graphics and Animation in MATLAB MCP Sessions

`fanimator` alone creates an animation — play or export it
only on request, and wrap the call (`evalc('writeAnimation(fig, gifFile)')`), because
`playAnimation`/`writeAnimation` otherwise corrupt the MCP output stream.
`writeAnimation`, `playAnimation` and `animationToFrame` take the figure (`fig = figure`),
not the `Animator` object `fanimator` returns. Figures can be closed between MCP calls, so
check the animation in the same call that creates it (`findall(fig, 'Type', 'animator')`);
guard later use with `if isgraphics(fig), close(fig); end`.

If displaying a symbolic value fails in an MCP call (`Unable to resolve the name 'jupyter.Idler'`
or `Dot indexing is not supported for variables of type double`, seen on R2026b prerelease builds),
the computation is fine: print it as text with `fprintf('%s\n', strtrim(evalc('disp(expr)')))`.

### 9. Deliver the Toolbox Result — Do Not Re-type It

Give the user the expression or function the toolbox produced (the `dsolve`/`int`/`simplify` result, the `matlabFunction` output, the `fanimator` animation) — never a re-typed formula, hand-written function file or frame loop, not even for readability; tidy it with `simplify`/`rewrite` instead.

## Core Workflow Patterns

### Creating Variables and Expressions

```matlab
% Multiple variables at once
syms a b c

% Variables with assumptions
syms a b c real
syms n positive integer
syms x
assume(x > 2)


% Symbolic matrices with auto-generated elements
syms A [3 3]                 % Creates A = [A1_1 A1_2 A1_3; ...]

% Symbolic vector
syms a [1 3]                 % Creates row vector a = [a1 a2 a3]

% Symbolic numbers (exact)
a = sym(1/3);           % Exact 1/3
piSym = sym(pi);        % Exact π
```

### Solving Algebraic Equations

```matlab
syms x y

% Single equation
sol = solve(x^2 - 5*x + 6 == 0, x);   % Returns [2; 3]

% System of equations
[solx, soly] = solve(x + y == 10, x - y == 2, x, y);

% Return all solutions along with the parameters in the solution and the conditions on the solution
[sol, params, conds] = solve(sin(x) == 0, x, 'ReturnConditions', true);

% Numerical solutions when analytic not possible
solN = vpasolve(x^5 - 3*x^4 + x - 1 == 0, x);
```

### Solving Recurrence Relations (R2026a+)

Use `solveRecurrence` — not `ztrans`/`iztrans` or hand-derived characteristic roots. If the result is
returned unevaluated (still contains `solveRecurrence(`), fall back to the z-transform. Without initial
conditions, check that an order-k recurrence returns k free constants (`C1`, ..., `Ck`): for second-order
inhomogeneous recurrences `solveRecurrence` can drop homogeneous terms (e.g. `n/2 + 3/4` for
`a(n+2) == 5*a(n+1) - 6*a(n) + n`). Then use the fallback below with symbolic initial values.
To guard older releases use `isMATLABReleaseOlderThan("R2026a")` — `exist('solveRecurrence')` returns 0 even
when it is available, because it is a `sym` method.

```matlab
syms a(n)
sol = solveRecurrence(a(n+2) == 5*a(n+1) - 6*a(n), a(n), [a(0) == 1, a(1) == 4]);  % 2*3^n - 2^n

% Fallback when solveRecurrence returns unevaluated (e.g. some inhomogeneous cases)
syms c(n) z Cz
sol2 = solveRecurrence(c(n+2) == 3*c(n+1) - 2*c(n) + n, c(n), [c(0) == 0, c(1) == 1]);
if contains(string(sol2), "solveRecurrence(")
    eqZ = ztrans(c(n+2) - 3*c(n+1) + 2*c(n) - n, n, z);
    eqZ = subs(eqZ, [ztrans(c(n), n, z), c(0), c(1)], [Cz, 0, 1]);
    sol2 = simplify(iztrans(solve(eqZ, Cz), z, n));
end
```

### Calculus

```matlab
syms x t n

% Differentiation
diff(sin(x), x)             % cos(x)
diff(x^3, x, 2)             % 6*x  (second derivative)

% Integration
int(x^2, x)                 % x^3/3  (indefinite)
int(x^2, x, 0, 1)           % 1/3    (definite, from 0 to 1)

% Limits
limit(sin(x)/x, x, 0)       % 1
limit(1/x, x, 0, 'right')   % Inf
limit(1/x, x, 0, 'left')    % -Inf

% Summation
symsum(1/n^2, n, 1, Inf)     % pi^2/6

% Taylor series
taylor(exp(x), x, 0, 'Order', 6)   % x^5/120 + x^4/24 + x^3/6 + x^2/2 + x + 1 

% Gradient, Hessian, Jacobian, Laplacian, Divergence, Curl — use dedicated functions, not manual diff
syms x y z
f = x^2*y + y^3;
gradient(f, [x, y])              % [2*x*y; x^2 + 3*y^2]
hessian(f, [x, y])               % [2*y, 2*x; 2*x, 6*y]
laplacian(f, [x, y])             % 2*y + 6*y = 8*y (trace of Hessian)
g = [x^2*y; 5*x + sin(y)];
jacobian(g, [x, y])              % [2*x*y, x^2; 5, cos(y)]
V = [x^2*y; y^2*z; z^2*x];
divergence(V, [x, y, z])         % 2*x*y + 2*y*z + 2*z*x
curl(V, [x, y, z])               % [-y^2; -z^2; -x^2]
```

### Matrix Operations

```matlab
syms a b c d
A = [a b; c d];

% Determinant
det(A)                   % a*d - b*c

% Inverse (fine for small matrices); to solve A*x = b use backslash (Rule 6)
inv(A)                   % Symbolic inverse
syms u v
x = A\[u; v];            % or linsolve(A, [u; v]); avoids building inv(A)

% Eigenvalues — fine for a small symbolic matrix (2x2, simple 3x3);
% larger or parametric matrices: numeric eig (Rule 6)
[V, D] = eig(A)

% Characteristic polynomial — use charpoly (compact and direct).
syms lambda
p = charpoly(A, lambda)

% Jacobian of a coordinate change
syms r(t) phi(t) theta(t);  % polar coordinates that are a function of time
R = [r*sin(phi)*cos(theta), r*sin(phi)*sin(theta), r*cos(phi)] % coordinate transform from spherical to Cartesian
jacobian(R,[r,phi,theta])
```

## Application Patterns

Read a reference **before writing code** when the task matches its trigger:

- **`references/dae-workflow.md`** — the model has algebraic constraints (DAE, constrained mechanics, circuits): index reduction, `decic`, and the error each misuse produces
- **`references/ode-solving.md`** — a symbolic ODE must be simulated numerically (no closed form, nonlinear, or parameterized), or `dsolve` returns complex/unwieldy forms
- **`references/control-systems.md`** — a transfer function or state-space model is derived from an ODE, or initial conditions enter a Laplace transform
- **`references/extract-pde-coefficients.md`** — a symbolic PDE goes to PDE Toolbox, especially with space-dependent coefficients (`pdeCoefficientsToDouble` pitfall)
- **`references/matlabFunction-patterns.md`** — generating a function from piecewise expressions, with grouped/vector inputs, or as a file (`'Vars'` must list every free symbol; file functions take scalar inputs)
- **`references/symbolic-to-c-code.md`** — C/C++ or MEX from a symbolic expression (`codegen -args` must match the generated signature)
- **`references/symmatrix-workflow.md`** — any work with whole-matrix symbols (`.'` vs `'`, `gradient` vs `diff` layout, which functions need `symmatrix2sym`)
- **`references/symunit-workflow.md`** — physical constants, custom units, or unit conversion (exact constant names; `u.kB` is the kilobit)
- **`references/plotting-and-display.md`** — plotting or animating symbolic expressions, or typesetting results in Live Scripts
- **`references/avoid-expression-swell.md`** — matrices larger than 3×3, parameter sweeps, or an expression that is growing large
- **`references/rewrite-combine-expressions.md`** — the *whole* expression must take a specific target form (valid `rewrite`/`combine` targets, log combination)
- **`references/pattern-substitution.md`** — a result must take a target form that `simplify`/`rewrite` cannot produce (e.g. Airy → Bessel functions, sum-to-product), or only *part* of an expression may change: apply an identity where its form appears, rewrite some function calls, replace subexpressions that meet a condition, or use a custom identity (`subs(..., Wildcards=..., Condition=...)`, R2026b+)
- **`references/simplification-and-polynomials.md`** — polynomial coefficients (`sym2poly` vs `coeffs`), a specific simplification strategy, or more than double precision (VPA from strings)

## Common Mistakes and Fixes

Rules 1–9 and the patterns above are not repeated here.

| Mistake | Fix |
|---------|-----|
| Computing gradient/Hessian/Jacobian/Laplacian/divergence/curl manually with `diff` | Use `gradient`, `hessian`, `jacobian`, `laplacian`, `divergence`, `curl` |
| Hand-typing a textbook formula because the `dsolve`/`int` result looks ugly | Keep the toolbox result: assumptions + `simplify(sol, 'Criterion', 'preferReal', 'Steps', 50)`; example in `references/ode-solving.md` |
| Manually extracting PDE coefficients by inspection | `pdeCoefficients(pdeeq, u)` — read `references/extract-pde-coefficients.md` |
| Hand-derived index reduction or consistent initial conditions for a DAE | `reduceDAEToODE`/`reduceDAEIndex` and `decic` — read `references/dae-workflow.md` |
| Using `ccode()` and manually building C files | `matlabFunction(..., 'File', ...)` then `codegen` — read `references/symbolic-to-c-code.md` |
| Adding `'Optimize'` to `matlabFunction` for a function handle | For handles only `'Vars'`; `'Optimize'` requires `'File'` — read `references/matlabFunction-patterns.md` |
| `sym('A', [n n])` for matrix-level algebra; `matlabFunction`/`symvar`/`double` on a `symmatrix` | `symmatrix('A', [n n])`; `symmatrix2sym` first — read `references/symmatrix-workflow.md` |
| Hard-coding or guessing physical constant names | Use `symunit` constants — read `references/symunit-workflow.md` for the exact names |
| Inventing a `combine`/`rewrite` target (e.g. `'power'`) | Only listed targets are valid — read `references/rewrite-combine-expressions.md` |
| `simplify`/`rewrite` on the whole expression, or a hand-written `children`/`isSymType` recursion, when only some subexpressions should change | Pattern `subs` with `Wildcards` (R2026b+) — read `references/pattern-substitution.md` |
| Manually building numeric arrays to plot a symbolic expression | `fplot`, `fsurf`, `fimplicit`, `fanimator` accept symbolic input — read `references/plotting-and-display.md` |

See also: application-specific mistakes in each reference file.

## Troubleshooting

**Issue**: `solve` returns empty or unexpected results
- **Check**: Are there assumptions restricting the domain? Use `assumptions` to check.
- **Try**: `solve(eqn, x, 'ReturnConditions', true)` to see conditions on solutions.
- **Try**: `vpasolve` for numeric solutions when no closed form exists.

See also: application-specific troubleshooting in each reference file.

----

Copyright 2026 The MathWorks, Inc.

----

# Avoiding Expression Swell

**Keep expressions symbolic only for as long as the
symbolic form is the goal.** The moment all the remaining unknowns are numeric,
switch to a numeric path. Substitute numbers early, expand late, and never form
a large intermediate you are about to throw away.

## Rule 1: Never Form `inv(A)` Just to Solve `A*x = b`

The symbolic inverse of an `n`-by-`n` matrix has no compact closed form: by
Cramer's rule every entry is a ratio of cofactor determinants, and a dense
`n`-by-`n` determinant expands to **`n!` additive terms**. So `inv(A)` for a
symbolic `A` produces `n^2` such ratios and blows up fast — a dense 5-by-5
inverse entry is already thousands of characters.

If you only need the solution `x`, solve the linear system directly. The
backslash operator and `linsolve` both work on symbolic matrices and never build
the full inverse.

**WRONG (forms a giant intermediate you immediately discard):**
```matlab
syms a b c d e f g h k real
A = [a b c; d e f; g h k];
b = sym('r', [3 1]);
x = inv(A)*b;          % builds every cofactor ratio, then multiplies
```

**CORRECT — backslash (preferred) or `linsolve`:**
```matlab
x = A\b;               % solves A*x = b without forming inv(A)
x = linsolve(A, b);    % equivalent; explicit linear-solve
```

Only compute `inv(A)` when the inverse *matrix itself* is the deliverable (for
example, you need a reusable formula for `A^-1`). To repeatedly apply the same
inverse to many right-hand sides, factor once (`[L,U,P] = lu(A)`) rather than
re-solving, or keep the matrix atomic with `symmatrix` so `A^-1*b` stays
unexpanded until you choose to expand it (see `references/symmatrix-workflow.md`).

The same reasoning applies to `A\B` versus `inv(A)*B`, and to normal-equations
least squares: write `x = (A.'*A)\(A.'*b)`, not `inv(A.'*A)*A.'*b`.

## Rule 2: Keep the Matrix Numeric When Its Entries Are Numeric

`det`, `inv`, `eig`, `rank`, and `null` are cheap and stable on numeric matrices
and explosive on symbolic ones. If every entry of a matrix is a number, do not
declare it `sym` at all — swell is caused purely by carrying symbols that were
never needed.

**WRONG (symbolic engine works `n!`-hard for a numeric answer):**
```matlab
A = sym([2 -1 0; -1 2 -1; 0 -1 2]);
d = det(A);            % symbolic determinant of a constant matrix
e = eig(A);            % symbolic eigenvalues -> nested radicals
```

**CORRECT (numeric matrix, numeric functions):**
```matlab
A = [2 -1 0; -1 2 -1; 0 -1 2];
d = det(A);            % fast, exact double
e = eig(A);            % [0.5858; 2; 3.4142]
```

When *only some* entries are symbolic parameters and you ultimately want numbers
over a range of those parameters, keep the setup symbolic but **evaluate
numerically inside the loop** — see Rule 5.

## Rule 3: Do Not Force a Symbolic `eig` / Characteristic-Root Solution

For a matrix larger than 2-by-2 (or a 3-by-3 with several free parameters),
symbolic eigenvalues are roots of the characteristic polynomial and are returned
as huge nested radicals — one eigenvalue of a general parametric 3-by-3 matrix
already runs to **thousands of characters**, a single eigenvalue of a fully
general symmetric 4-by-4 is **well over 100,000 characters**, and for degree ≥ 5
no radical form exists at all (Abel–Ruffini). Rooting the characteristic
polynomial symbolically makes this worse.

**WRONG:**
```matlab
syms lambda
A = sym('A', [4 4]);
lambdas = solve(det(A - lambda*eye(4)) == 0, lambda);   % swell, may hang
```

**CORRECT — choose by what you actually need:**
```matlab
% (a) You need the characteristic polynomial as an object: use charpoly,
%     which is far more compact than expanding a symbolic determinant.
p = charpoly(A, lambda);

% (b) You need eigenvalues for specific numbers: substitute, then use numeric eig.
%     The substitution vector supplies a value for each symbol in symvar(A) order.
Anum = double(subs(A, symvar(A), [1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16]));
ev = eig(Anum);

% (c) You need exact/high-precision eigenvalues of a FIXED numeric matrix:
%     use vpa/eig on the sym matrix, not solve on the char-poly.
ev = eig(sym(Anum));            % exact where a closed form exists
ev = vpa(eig(sym(Anum)), 32);   % 32-digit numeric eigenvalues
```

### Do not route eigenvalues through the characteristic polynomial

Once the entries are numeric, get eigenvalues from `eig` directly — do **not**
form the characteristic polynomial and then root it. Going through the polynomial
coefficients is a classic numerically unstable step (Wilkinson): the map from
matrix to polynomial coefficients is ill-conditioned, so `roots(charpoly(M))` is
measurably less accurate than `eig(M)` — typically a few times worse for a
well-separated spectrum, and an order of magnitude or more worse for a clustered
one such as `{1, 2, 2.001, 1000}`. `eig` is also faster and never needs
coefficient formation.

```matlab
ev = eig(M);                 % CORRECT: accurate and stable
ev = roots(charpoly(M));     % WRONG: less accurate; ill-conditioned coefficients
```

### Never use `solve` for eigenvalues of a *parametric* matrix

`solve(charpoly(A, lambda) == 0, lambda)` on a matrix with symbolic parameters is
the worst option, for reasons beyond swell:

- The roots often come back as unresolved `root(poly, z, k)` (RootOf) objects —
  observed even for a parametric 3-by-3 (cubic), and the norm for degree ≥ 4 — and
  `solve` warns *"Solutions are only valid under certain conditions"*, so the
  branch labeling can be wrong for some parameter values.
- `matlabFunction` refuses to compile `root(...)` to an anonymous handle,
  erroring with *"Unable to generate code for 'root' for use in anonymous
  functions. Use option 'File' to write code for root to a file instead."* The
  `'File'` fallback does succeed, but the generated file wraps `vpasolve` — so
  each sweep point pays a numerical polynomial-root solve rather than a numeric
  eigenvalue step, and inherits the branch-labeling risk above.

So for eigenvalue behavior across a parameter sweep, build the matrix symbolically
once, convert **the matrix** to a function handle with `matlabFunction`, and call
numeric `eig` at each parameter value — never compile or `solve` the
characteristic polynomial (Rule 5).

## Rule 4: Substitute Numbers, Not Large Expressions — and Substitute Late

`subs(expr, x, g)` textually replaces **every** occurrence of `x` with `g`. If
`g` is itself a large expression, each copy inflates `expr`, and a later
`expand`/`simplify` multiplies the damage. Substituting `x^5+x^4+...+1` with a
degree-10 polynomial and expanding turns a 29-character expression into ~900
characters — and that is a tiny case.

**Two guidelines:**

1. **Prefer numeric substitution.** If the value you are substituting is (or can
   be) a number, substitute the number, not a symbolic expression that still has
   to be expanded.
2. **Substitute as late as possible**, ideally last. Do the symbolic work on the
   small expression, then plug values in once at the end.

**WRONG (copies a big symbolic `g` into every `x`, then expands):**
```matlab
syms x y
f = x^5 + x^4 + x^3 + x^2 + x + 1;
g = (y + 1)^10;
fBig = expand(subs(f, x, g));    % hundreds of terms
```

**CORRECT — collapse `g` to a number before substituting:**
```matlab
gVal = double(subs(g, y, 1.5));  % g is numeric here
val  = double(subs(f, x, gVal)); % one small numeric substitution
```

**CORRECT — for many values, compile once and loop (no repeated `subs`):**
```matlab
fx = matlabFunction(f, 'Vars', x);   % @(x) ...
yv = linspace(0, 2, 100);
vals = fx((yv + 1).^10);             % vectorized numeric evaluation
```

Repeatedly calling `subs` in a loop on a growing symbolic expression is a classic
swell/perf trap: convert to a function handle with `matlabFunction` once and call
it numerically instead (see `references/matlabFunction-patterns.md`).

## Rule 5: Symbolic Setup, Numeric Sweep

When the model is naturally symbolic but the deliverable is numbers over a range
of a parameter, do not try to carry a closed-form symbolic result through the
sweep. Set up symbolically, convert to numeric once, then iterate numerically.

```matlab
syms k2
M = diag([1 2 1.5]);
K = [100+k2, -k2, 0; -k2, k2+200, -200; 0, -200, 200];

% Compile the parameter-dependent matrix to a numeric function ONCE.
Kfun = matlabFunction(K, 'Vars', k2);

k2vals = linspace(50, 500, 200);
freqs = zeros(numel(k2vals), 3);
for i = 1:numel(k2vals)
    freqs(i,:) = sort(sqrt(eig(Kfun(k2vals(i)), M))).';   % numeric eig each step
end
plot(k2vals, freqs);
```

This keeps every step small and fast. Attempting `eig` on the symbolic `K`, or
`solve(det(K - w^2*M) == 0)`, produces unwieldy radicals for no benefit.

**Compile the matrix, not the characteristic polynomial.** The function handle
must return the *matrix*, so numeric `eig` runs at each step. A tempting variant —
compile or `solve` the characteristic polynomial and root it per parameter value —
is both slower and less accurate (Rule 3), and for degree ≥ 4 the parametric
`solve` returns `root(...)` objects that `matlabFunction` cannot even compile.

```matlab
syms lam
% CORRECT: compile the MATRIX, call numeric eig each step
Kfun = matlabFunction(K, 'Vars', k2);
ev   = sort(eig(Kfun(k2val)));

% WRONG (a): compile the char-poly and root it per parameter value.
% The handle compiles, but rooting the coefficients is ill-conditioned (Rule 3).
pfun = matlabFunction(charpoly(K, lam), 'Vars', {lam, k2});
ev   = sort(roots([pfun(1,k2val), ...]));   % less accurate than eig

% WRONG (b): solve the char-poly symbolically. For degree >= 4 (and often 3) this
% returns root(...) objects. matlabFunction refuses to compile them to a handle;
% its 'File' mode wraps vpasolve per call, so each point solves the polynomial
% numerically anyway -- slower than eig on the compiled matrix, with the same
% branch-labeling risk from solve.
sols = solve(charpoly(K, lam) == 0, lam);   % returns root(...)
```

## Rule 6: Expand and Simplify Only When Necessary

`expand`, and to a lesser degree `simplify`, are swell amplifiers: a compact
factored form can explode when multiplied out. Keep results factored unless a
later step genuinely needs the expanded form (e.g., reading off polynomial
coefficients).

```matlab
syms x
p = prod(x - (1:8));     % (x-1)(x-2)...(x-8): compact, factored
% Leave it factored if you only need roots or to evaluate it.
% expand(p) only when you truly need the monomial coefficients.
```

Other targeted, swell-aware habits:

- Use `simplifyFraction` instead of a full `simplify` when you only need a
  rational expression reduced.
- Bound `simplify` work with `simplify(expr, 'Steps', N)` rather than letting it
  search unboundedly on a large input.
- Use `collect(expr, x)` or `coeffs(expr, x)` to pull out coefficients instead of
  expanding the whole expression and reading terms by eye.
- Substitute numeric parameters **before** `solve`/`int`/`dsolve` when those
  parameters are known numbers — a symbolic parameter can turn a closed-form
  problem into an intractable one.

```matlab
syms x k
eqn = x^3 - k*x + 1 == 0;
roots = vpasolve(subs(eqn, k, 5), x);   % substitute k first, then solve
```

## Decision Guide

| You want… | Don't | Do |
|-----------|-------|----|
| Solution of `A*x = b` | `inv(A)*b` | `A\b` or `linsolve(A,b)` |
| Least-squares solution | `inv(A.'*A)*A.'*b` | `(A.'*A)\(A.'*b)` |
| `det`/`eig`/`rank` of a constant matrix | declare it `sym` | keep it numeric |
| Eigenvalues of a large/parametric matrix | `solve(det(A-λI)==0)` | numeric `eig` after `subs` |
| Eigenvalues of a fixed numeric matrix | `roots(charpoly(M))` (ill-conditioned) | `eig(M)` (or `eig(sym(M))`/`vpa` for exact) |
| Eigenvalues across a parameter sweep | `solve`/root the char-poly per point | compile the **matrix** with `matlabFunction`, numeric `eig` each step |
| Value of `f` at a big expression `g` | `subs(f,x,g)` then `expand` | collapse `g` to a number, or `matlabFunction` + evaluate |
| Numbers over a parameter range | one closed-form symbolic result | symbolic setup → `matlabFunction` → numeric loop |
| Coefficients of a polynomial | `expand` then read terms | `coeffs(expr, x)` / `collect(expr, x)` |
| Reduced rational expression | full `simplify` | `simplifyFraction` |

## Common Mistakes

| Mistake | Why It Swells | Fix |
|---------|---------------|-----|
| `x = inv(A)*b` for a symbolic system | `inv(A)` builds `n^2` cofactor ratios, each with up to `n!` terms | `x = A\b` or `linsolve(A,b)` |
| `det`/`eig` on a `sym`-wrapped numeric matrix | Symbolic engine does `n!`-scale work for a numeric answer | Keep the matrix numeric |
| `solve(det(A - lambda*eye(n)) == 0, lambda)` | Symbolic char-poly roots are giant radicals (none for `n ≥ 5`) | numeric `eig` after `subs` |
| `solve(charpoly(A,lambda)==0)` for a parametric matrix | Returns `root(...)` objects — `matlabFunction` refuses a handle for them, and its `'File'` fallback wraps `vpasolve` per call. Slower than `eig` on the compiled matrix, and may be branch-invalid | Compile the matrix, numeric `eig` per parameter |
| `roots(charpoly(M))` for a numeric matrix | Matrix→coefficient map is ill-conditioned (Wilkinson); measurably less accurate than `eig` (worse for clustered spectra) | `eig(M)` directly |
| `subs(expr, x, bigExpr)` then `expand` | `bigExpr` is copied into every `x`, then multiplied out | Substitute a number, or substitute last |
| Calling `subs` on a growing expr inside a loop | Each iteration re-substitutes into a larger expression | `matlabFunction` once, then call numerically |
| `expand`/`simplify` "just in case" | Turns a compact factored form into many terms | Keep factored; expand only when a later step needs it |
| Keeping known numeric parameters symbolic through `solve`/`int` | A solvable problem becomes intractable | `subs` numeric parameters in first |

## Troubleshooting

**Issue**: A symbolic operation hangs, runs for minutes, or returns a screenful of terms
- **Check**: Is a large intermediate being formed and then discarded (e.g., `inv(A)` on the way to `A\b`)?
- **Check**: Are known numeric parameters still symbolic? Substitute them first with `subs`.
- **Try**: Switch to the numeric path — `matlabFunction` then evaluate, or numeric `eig`/`det`/`\`.

**Issue**: `subs` produces an enormous expression
- **Cause**: The replacement value is itself a large expression copied into every occurrence.
- **Fix**: Substitute a numeric value instead, or defer the substitution to the last step and avoid the following `expand`.

**Issue**: Result is correct but unreadable / cannot be converted to code
- **Try**: Keep it factored (skip `expand`); use `collect`/`coeffs` for coefficients; or evaluate numerically if a closed form is not actually required.

**Issue**: `matlabFunction` errors with *"Unable to generate code for 'root' for use in anonymous functions"*
- **Cause**: The expression contains unresolved `root(...)` (RootOf) objects — typically from `solve` on a degree ≥ 4 polynomial with symbolic parameters, such as a parametric characteristic polynomial.
- **Fix**: The error message suggests `'File'` output, which does succeed — but the generated file calls `vpasolve` per invocation, so each point still pays a numerical polynomial-root solve. For eigenvalues, don't `solve`/root the characteristic polynomial at all; compile the *matrix* with `matlabFunction` and call numeric `eig` at each parameter value (Rule 3, Rule 5).

----

Copyright 2026 The MathWorks, Inc.

----

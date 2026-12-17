# Pattern-Based Substitution

Starting in R2026b, `subs` supports **pattern matching**. Mark fresh symbolic variables as
*wildcards*; each wildcard can match any subexpression, and an optional *condition* decides which
matches are replaced. Use this for a **targeted** rewrite: `simplify` and `rewrite` act on the whole
expression and may change parts the user wants to keep.

```matlab
exprnew = subs(expr, match, replacement, Wildcards=vars)
exprnew = subs(expr, match, replacement, Wildcards=vars, Condition=condition)
```

Before R2026b (guard with `isMATLABReleaseOlderThan("R2026b")`), fall back to plain `subs` with
explicit subexpressions, or `mapSymType` for "every call of one function".

## When to use it

| User intent | Approach |
|---|---|
| "Apply identity X only where it appears" | `subs` with wildcards |
| "Rewrite only the `sin` terms as exponentials" | `match = sin(w)`, `replacement = rewrite(sin(w),"exp")` — or `mapSymType(expr, "sin", @(t) rewrite(t,"exp"))` |
| "Replace every positive / integer / small constant" | wildcard + `Condition` |
| "Express the `dsolve`/`int` result using function F instead of G" | custom identity with symfun `match` and `replacement` |
| "Simplify the expression" (no specific form) | `simplify`, not patterns |
| Replace a known variable or exact subexpression | plain `subs(expr, old, new)` |
| Replace a few known, explicitly written terms | plain `subs(expr, [t1 t2 t3], [r1 r2 r3])`; use patterns when the terms are many, unknown or generated |

Do **not** write manual recursion with `children` and `isSymType` to find and replace
subexpressions of a certain shape. Pattern `subs` does that (`mapSymType` is fine when every call of
one function type is rewritten the same way).

**Print and return the `subs` result itself.** Do not type the target form by hand and only verify
it against the original (`isAlways`, `simplify` of the difference). That is a re-typed formula, not a
toolbox result.

## Core usage

```matlab
syms x y
syms w                                   % wildcard: a fresh variable NOT used in expr

% Apply an identity only where its exact form appears
expr = cos(x)^2 + sin(x)^2 + tan(y)^2 + x;
subs(expr, cos(w)^2 + sin(w)^2, 1, Wildcards=w)
% -> tan(y)^2 + x + 1      (simplify(expr) would instead rewrite tan in terms of sin/cos)

% Rewrite only some functions
expr = 2*sin(x) + 3*cos(x);
subs(expr, sin(w), rewrite(sin(w),"exp"), Wildcards=w)
% -> cos(x) term is untouched, sin(x) becomes exponentials

% Conditional replacement
syms a b
syms c integer
M = [a 2 3; 3 4 b; 3 3 c];
subs(M, w, 5, Wildcards=w, Condition=@(w) in(w,"integer"))
% -> [a 5 5; 5 5 b; 5 5 5]
```

### Multiple wildcards

```matlab
syms u v
expr = sin(x)*cos(y) + cos(x)*sin(y);
subs(expr, sin(u)*cos(v) + cos(u)*sin(v), sin(u+v), Wildcards=[u v])
% -> sin(x + y)
subs(expr, sin(u)*cos(v) + cos(u)*sin(v), sin(u+v), Wildcards=[u v], ...
     Condition=@(u,v) isSymType(u,"variable") & isSymType(v,"variable"))
% -> sin(x + y)   (only for plain variables as arguments)
```

### Reaching a target form: chain toolbox steps and identities

When the user asks for a specific form (e.g. sum-to-product), let the toolbox do every step: rewrite,
expand into the pattern's form, apply one identity per `subs` call, then group. Example, two beating
waves:

```matlab
syms a w1 w2 t u v c
s = a*exp(1i*w1*t) + a*exp(1i*w2*t);
s = expand(rewrite(s, "sincos"));          % Euler: a*cos(t*w1) + a*cos(t*w2) + a*sin(t*w1)*1i + ...
s = subs(s, c*cos(u) + c*cos(v), 2*c*cos((u+v)/2)*cos((u-v)/2), Wildcards=[c u v]);
s = subs(s, c*sin(u) + c*sin(v), 2*c*sin((u+v)/2)*cos((u-v)/2), Wildcards=[c u v]);   % c binds a*1i
s = collect(s, cos((w1*t - w2*t)/2))       % product form; isAlways may not prove it, check numerically
```

Group a common factor with `collect(s, f)`. `factor(s, f)` errors unless `f` is a symbolic variable
("Second argument must be vector of symbolic variables").

### Custom identities with symbolic functions

You can define `match` and `replacement` as symfuns of the wildcard. This keeps the identity
readable and lets you evaluate both sides numerically.

`rewrite` has no Bessel target, so identities like these are applied with pattern `subs`. `dsolve`
returns both kinds of Airy function, so apply **both** identities (Ai and Bi), or Airy terms remain:

```matlab
syms w
g = 2/3*w^(3/2);
match_Ai(w) = airy(0,w);
replacement_Ai(w) = w^(1/2)/3*(besseli(-1/3,g) - besseli(1/3,g));       % DLMF 9.6.1
match_Bi(w) = airy(2,w);
replacement_Bi(w) = (w/3)^(1/2)*(besseli(1/3,g) + besseli(-1/3,g));     % DLMF 9.6.3

syms y(x)
sol = dsolve(diff(y,2) - x*y == 0);              % C1*airy(0,x) + C2*airy(2,x)
sol = subs(sol, match_Ai, replacement_Ai, Wildcards=w);
sol = subs(sol, match_Bi, replacement_Bi, Wildcards=w);   % no airy(...) left
```

Both identities hold only for `|arg(w)| < 2*pi/3`, so for real arguments only for `w > 0`. At
`x = -1.3` the substituted solution above is off by O(1). When the result must be valid as a whole,
restrict the substitution. `assume(x > 0)` is required, otherwise the condition cannot be proven and
nothing is replaced:

```matlab
assume(x > 0)
sol = dsolve(diff(y,2) - x*y == 0);
sol = subs(sol, match_Ai, replacement_Ai, Wildcards=w, Condition=@(w) w > 0);
sol = subs(sol, match_Bi, replacement_Bi, Wildcards=w, Condition=@(w) w > 0);
```

## Rules (errors if violated)

1. **Wildcards must not appear in `expr`.** Declare fresh variables (`syms w u v`) for them.
   Error: `symbolic:subs:WildcardsInInput`.
2. **One `match`/`replacement` pair per call.** A vector or a cell with several pairs errors with
   `symbolic:subs:OnlySingleSubstitution`. To apply several identities, chain `subs` calls (see
   [Applying several rules](#applying-several-rules-most-specific-first)). `expr` itself can be a
   matrix (or a struct of syms); the pattern is applied element by element.
3. **`Wildcards` is a symbolic variable or a vector of symbolic variables.** An expression errors
   with `symbolic:subs:WildcardsMustBeVectorOfIdents`, and a string array is rejected.
4. **`Condition` requires `Wildcards`** (`symbolic:subs:NoConditionWithoutWildcards`) and must be an
   anonymous function whose argument names match the wildcards exactly, in the same order. For
   `Wildcards=[u v]`, write `@(u,v) ...`, not `@(v,u) ...`, `@(t) ...`, `@(varargin) ...`, or a named
   function handle (`symbolic:subs:ConsistentWildcardsAndConstraintArg`). Inside a function, use a
   fixed wildcard name and check it against `expr` (`w = sym('w'); assert(~has(expr, w))`).
   A generated name (`matlab.lang.makeUniqueStrings`) no longer matches `@(w) ...` once it is renamed.
5. **Pattern mode needs the full 3-argument form** `subs(expr, match, replacement, ...)`.
   `subs(expr, replacement, Wildcards=w)` is not supported.
6. **`match` cannot be an equation or relation.** `expr` can be one, but a pattern such as `u == v`
   or `u < v` errors with `Invalid object 'u = v'`.
7. **No pattern `subs` on `symmatrix`.** With a `symmatrix` expression, or a `symmatrix` wildcard,
   `subs(..., Wildcards=...)` errors with only `Too many input arguments`. Plain `subs` works on
   `symmatrix`. For patterns, convert with `symmatrix2sym` first, which loses the matrix-level form.

## How matching behaves (gotchas)

- **Matching depends on the expression's form.** It looks at the expression as stored, not at
  equivalent forms. `sin(w)^2 + cos(w)^2 → 1` does nothing on `(sin(x)+cos(x))^2`, but works on
  `expand((sin(x)+cos(x))^2)`, giving `2*cos(x)*sin(x) + 1`. If a pattern doesn't fire, try
  `expand`, `collect`, `combine`, or `rewrite` to bring the expression into the pattern's form first
  (use only documented `combine`/`rewrite` targets).
- **Wildcards do not match the identity elements 1 and 0.** A wildcard factor must match an
  actual factor, and a wildcard term must match an actual term. So `w1*sin(w2)` matches
  `2*sin(x)` but **not** a bare `sin(x)`, because no implicit coefficient 1 is assumed. In the
  same way, `w1 + sin(w2)` does not match a bare `sin(x)`, because no implicit `+ 0` is assumed.
  To cover both cases, use the plainer pattern when it is enough (`sin(w2)` matches inside
  `2*sin(x)` too). Otherwise apply the more specific form first and the general form second:
  ```matlab
  s = subs(s, w1*sin(w2), rep1, Wildcards=[w1 w2]);   % 1. terms with a coefficient
  s = subs(s, sin(w2),    rep2, Wildcards=w2);        % 2. remaining bare sin terms
  ```
- **Sums and products match in any order and on sub-sums.** The pattern `cos(w)^2 + sin(w)^2` is
  found inside a longer sum, regardless of term order.
- **A bare wildcard matches the smallest pieces.** Matching is non-greedy and starts with the
  smallest subexpressions. `subs(x + y*z, w, 3, Wildcards=w)` gives `12` (each of `x`, `y`, `z`
  becomes 3), not `3`. Use a `Condition` or a more specific pattern to control this.
- **One pass only, and overlapping matches are dropped.** The matcher runs once and lists the
  candidate matches from smallest to largest. If a candidate contains a smaller one already
  chosen, it is discarded. Then all the remaining matches are replaced at once, and `subs` does
  not repeat until nothing changes. So with nested calls only the innermost one is replaced:
  ```matlab
  subs(sin(sin(x)), sin(w), cos(w), Wildcards=w)
  % -> sin(cos(x))     (candidates: sin(x), then sin(sin(x)), which contains it and is dropped)
  ```
  To rewrite every level, call `subs` repeatedly until the result stops changing:
  ```matlab
  old = [];
  while ~isequal(old, s)
      old = s;
      s = subs(s, match, replacement, Wildcards=w);
  end
  ```
  Make sure the replacement cannot reintroduce the pattern, or the loop never terminates.
- **A negative coefficient is treated as a unary minus around the rest of the term.** In MATLAB,
  unary minus (`uminus`) is an operator: `-x` means "minus applied to x". The symbolic engine has
  no such operator. Internally it stores `-2*sin(x)` as a product with the factors `sin(x)` and
  `-2`, and `-x` as `x*(-1)`. Matching against that internal form would give results that
  surprise MATLAB users. So pattern `subs` puts back a unary minus, in both the expression and
  the pattern, before matching. The matcher therefore sees `-2*sin(x)` as `-(2*sin(x))`, and
  `x - y` as `x + (-y)`. As a result:
  - A wildcard coefficient binds to the **positive** part, and the sign stays outside:
    ```matlab
    subs(-2*sin(x), w1*sin(w2), w1 + 10, Wildcards=[w1 w2])   % -> -12  (w1 = 2, not -2)
    subs(-2*sin(x) + 3*sin(y), w1*sin(w2), w1*cos(w2), Wildcards=[w1 w2])
    % -> 3*cos(y) - 2*cos(x)    (coefficient rewrites keep the sign correctly)
    ```
    Do not write a condition such as `@(w1,w2) w1 < 0` to pick out negative terms. It never
    holds, because `w1` is always the positive part:
    ```matlab
    subs(-2*sin(x), w1*sin(w2), 0, Wildcards=[w1 w2], Condition=@(w1,w2) w1 < 0)
    % -> -2*sin(x)   (unchanged)
    ```
  - A `-w` pattern matches negated terms and differences:
    ```matlab
    subs(x - y,   -w, w, Wildcards=w)   % -> x + y
    subs(-sin(x), -w, w, Wildcards=w)   % -> sin(x)
    ```
  - A `-w` pattern does **not** match a bare negative number, because a number is not a negated
    term: `subs(x - 3, -w, w, Wildcards=w)` returns `x - 3` unchanged. To act on negative
    constants, use a bare `w` with a condition instead. A bare wildcard sees `-3` as a whole
    number:
    ```matlab
    subs(x - 3, w, 7, Wildcards=w, Condition=@(w) isSymType(w,"constant") & w < 0)
    % -> x + 7
    ```
- **Rational and complex constants are split.** A bare wildcard can match the numerator and the
  denominator of `2/3`, and the real and imaginary parts of complex constants, as well as the
  whole number. This matters for numeric conditions: with `Condition=@(w) isSymType(w,"constant")`,
  replacing by 5 turns `x + 2/3` into `x + 1` (5/5) and `x + (2+3i)` into `x + 5 + 5i`.
- **Wildcards match operands, not function names.** `w(x)` cannot be used to match "any function
  of x". Write one pattern per function (`sin(w)`, `cos(w)`, ...).
- **A wildcard inside arithmetic does not match a number.** `x^(s-1)` matches `x^(y-1)`
  structurally, but silently skips `x^(-2/3)` (stored as `1/x^(2/3)`), because the matcher does not
  solve `s - 1 = -2/3`. A test on a symbolic case is therefore misleading. Put the bare wildcard
  where the number sits and shift the replacement:
  `subs(expr, int(x^p*h, x, 0, Inf), gamma(p+1)*zeta(p+1), Wildcards=p)` with
  `h = 1/(exp(x)-1) - 1/x`, for the identity stated in `s = p + 1`.
- **Bound variables are matched literally.** The integration (or summation) variable cannot be a
  wildcard: `Wildcards=[p v]` with `int(..., v, ...)` errors with "Integration must be with respect
  to a variable". A pattern `int(..., v, ...)` does not match `int(..., t, ...)`, so write the pattern
  with the same integration variable as `expr`.

## Applying several rules: most specific first

Each `subs` call applies one rule. To apply a set of related rules, call `subs` once per rule,
**ordered from most specific to most general**. If you swap the order, the general rule consumes
the matches and the specific rule never fires:

```matlab
syms x y w
syms E E2
s = exp(2*x) + exp(y);
s1 = subs(s,  exp(2*w), E2*w, Wildcards=w);    % 1. specific: doubled argument
s1 = subs(s1, exp(w),   E*w,  Wildcards=w)     % 2. general: anything left
% -> E2*x + E*y
s2 = subs(subs(s, exp(w), E*w, Wildcards=w), exp(2*w), E2*w, Wildcards=w)
% -> 2*E*x + E*y    (swapped: exp(w) also consumed exp(2*x))
```

A typical case is an identity with a simpler form for real arguments: apply the real-argument rule
first, with `Condition=@(w) in(w,"real")`, then the general rule to whatever is left.

Each later call sees the output of the earlier ones. So make sure an earlier replacement does not
contain something a later, more general pattern would rewrite again, unless that is intended.

## Conditions and assumptions

- `subs` evaluates the condition on each candidate match and proves it with
  `isAlways(..., Unknown=false)`. **A condition that cannot be proven is treated as false**, so
  that match is not replaced. Do not wrap the condition in `isAlways` yourself. Comparisons between
  free symbols (`@(u,v) u ~= v`) usually cannot be proven, so they replace nothing.
- Symbolic variables are **complex by default**. A condition such as
  `@(w) (-1 <= w) & (w <= 1)` does not hold for `sin(x)` until you run `assume(x,"real")`. If a
  conditional substitution "does nothing", check the assumptions first.
- Choose the type test carefully:
  - `isSymType(w,"integer")` checks the **literal** type, so a variable declared with
    `syms c integer` does not match (its type is `"variable"`).
  - `in(w,"integer")` uses **assumptions**, so `c` matches.
- Useful conditions:
  - `@(w) w > 0`
  - `@(w) (0 < w) & (w < 5)`
  - `@(w) ~has(w, x)` (no dependence on `x`)
  - `@(w) isSymType(w,"constant")`
  - `@(w) isSymType(w,"symfun")`
  - `@(w) in(w,"integer")`

## Verifying custom identities

`isAlways(lhs == rhs)` often cannot prove special-function identities and returns `false` with
a warning. That does not mean the identity is wrong. Check it numerically at one or two points in the
intended domain instead, where both sides can be evaluated reliably. Check the identity, not every
term the substitution produced. For an identity involving a singular integral, `vpaintegral` may
fail; use `integral` with the interval split near the singularity. If that is still inaccurate, report
the check as approximate instead of tuning the quadrature:

```matlab
vpa(match_Ai(2.567)) - vpa(replacement_Ai(2.567))   % ~ 0
```

Many identities hold only on part of the domain (for example, real `w > 0` for branch cuts).
When that's the case, restrict the substitution with a `Condition` (`@(w) w > 0`) or with
assumptions on the variables, so the rewrite stays correct.

## Troubleshooting

**Issue: `subs` returns the expression unchanged.** Check, in this order:
- the expression's form: `expand`/`collect`/`combine`/`rewrite` it first (see the gotchas above);
- an implicit 1 or 0 in the pattern (`w1*sin(w2)` against a bare `sin(x)`): use the plainer pattern;
- a condition that cannot be proven: add assumptions, or use `in(w,...)` instead of `isSymType(w,...)`;
- a sign test on a coefficient wildcard (`w1 < 0`): match the sign with a `-w` pattern instead.

**Issue: an error identifier starting with `symbolic:subs:`.** See [Rules](#rules-errors-if-violated).

**Issue: only the innermost occurrence was replaced** (e.g. `sin(sin(x))`). Call `subs` repeatedly
until the result stops changing (see the gotchas above).

**Before simplifying the result:** use `simplify` only afterwards, and only if the user wants it. It may
undo the targeted form.

----

Copyright 2026 The MathWorks, Inc.

----

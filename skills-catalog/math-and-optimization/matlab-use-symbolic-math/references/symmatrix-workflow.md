# Symmatrix Workflow

Use `symmatrix` to create symbolic matrix variables that behave as atomic objects — like textbook linear algebra where A, B, x are whole matrices, not arrays of scalar elements.

## When to Use `symmatrix` vs `sym`

| Need | Use |
|------|-----|
| Textbook-style formulas: `A^(-1)*b`, `det(A)`, `trace(A*B)` | `symmatrix` |
| Element-wise access: `A(1,2)`, substituting specific values | `sym('A', [n n])` |
| Matrix calculus: derivatives of matrix expressions | `symmatrix` |
| Numerical evaluation with specific entries | Convert with `symmatrix2sym` first |

## Key Functions

| Function | Purpose | Since |
|----------|---------|-------|
| `symmatrix('A', [m n])` | Create m-by-n atomic symbolic matrix | R2021a |
| `symmatrix('A', n)` | Create n-by-n square atomic symbolic matrix | R2021a |
| `symmatrix2sym(X)` | Expand to element-wise sym matrix | R2021a |
| `symfunmatrix(expr, vars)` | Create symbolic matrix function | R2022a |
| `symfunmatrix2symfun(X)` | Expand to element-wise symfun matrix | R2022a |

## Supported Operations on `symmatrix`

These produce compact, formula-level results:

- Arithmetic: `A + B`, `A * B`, `A - B`, `scalar * A`
- Inverse: `inv(A)` or `A^(-1)`
- Solve: `A\b` (displays as `A^-1*b`; same compact form, consistent with the no-`inv(A)*b` rule)
- Element access: `A(i,j)` (returns a 1x1 symmatrix such as `A1_2`)
- Transpose: `transpose(A)` or `A.'`
- Determinant: `det(A)`
- Trace: `trace(A)`
- Powers: `A^n`
- Concatenation: `[A B; C D]`

## Operations Requiring Conversion to `sym`

These do NOT work directly on `symmatrix` — convert first with `symmatrix2sym`:

- `eig(A)` — eigenvalues/eigenvectors
- `svd(A)` — singular value decomposition
- `rank(A)` — matrix rank
- `null(A)` — null space
- `solve(...)` — no symmatrix support; solve at matrix level by hand (e.g. `A\b`) or convert
- `matlabFunction`, `symvar`, `sum`, `prod`, `cumsum`, `min`, `max`, `mean` — error
  `Convert input of class 'symmatrix' to 'sym' using 'symmatrix2sym' ...`
- `double(A)` — errors while entries are symbolic; `subs` then convert
- `string(A)`, `char(A)`, `sprintf('%s', A)` — error `Conversion to string from symmatrix is not possible`.
  Print the matrix-level form with `fprintf('%s\n', strtrim(evalc('disp(A)')))` (e.g. `x.'*A + x.'*A.'`),
  or the entries with `string(symmatrix2sym(A))`
- `<`, `>`, `<=`, `>=`, `&`, `|`, `~` — not defined for symmatrix

## Pattern: Numeric Function From a Matrix-Level Formula

Derive at matrix level, then convert the result **and** each matrix variable before `matlabFunction`:

```matlab
A = symmatrix('A', [3 3]);
v = symmatrix('v', [3 1]);
b = symmatrix('b', [3 1]);
g = gradient(v.'*A*v - 2*b.'*v, v);       % A.'*v + A*v - 2*b
gFun = matlabFunction(symmatrix2sym(g), ...
    'Vars', {symmatrix2sym(A), symmatrix2sym(v), symmatrix2sym(b)});
gNum = gFun(magic(3), [1; 2; 3], [1; 1; 1]);   % [52; 70; 52]
```

## Pattern: Textbook Linear Algebra

```matlab
% Create atomic matrices
A = symmatrix('A', [3 3]);
b = symmatrix('b', [3 1]);

% Matrix-level operations (results stay compact)
x = A\b;                  % Displays as: A^-1*b
detA = det(A);             % Displays as: det(A)
trAB = trace(A * A.');     % Displays as: trace(A*A.')

% Convert to element-wise when needed
x_elements = symmatrix2sym(x);  % Expands using Cramer's rule
```

## Pattern: Matrix Calculus (Vector Derivative)

```matlab
A = symmatrix('A', [3 3]);
x = symmatrix('x', [3 1]);
b = symmatrix('b', [3 1]);
f = x.'*A*x - 2*b.'*x;  % Use .' — symmatrix is complex and takes no assumptions, so ' adds conj terms

% Column gradient (textbook form): gradient
g = gradient(f, x);     % Returns A.'*x + A*x - 2*b  (3x1)

% Row derivative (Jacobian layout): diff
dfdx = diff(f, x);      % Returns x.'*A - 2*b.' + x.'*A.'  (1x3)
```

## Pattern: Convert to Numeric

```matlab
A = symmatrix('A', [2 2]);
b = symmatrix('b', [2 1]);
x = A\b;

% Expand to symbolic elements
x_sym = symmatrix2sym(x);

% Substitute numeric values
A_sym = symmatrix2sym(A);
b_sym = symmatrix2sym(b);
A_num = [1 2; 3 4];
b_num = [5; 6];
oldVars = [A_sym(:).', b_sym(:).'];
newVals = [A_num(:).', b_num(:).'];
x_num = double(subs(x_sym, oldVars, newVals));
```

## Common Mistakes

| Mistake | Why It's Wrong | Correct Approach |
|---------|---------------|-----------------|
| `sym('A', [3 3])` for textbook-style algebra | Creates 9 scalar variables (A1_1, A1_2, ...), not an atomic matrix | `symmatrix('A', [3 3])` |
| Calling `eig(A)` on a symmatrix | Not supported — throws error | `eig(symmatrix2sym(A))` |

----

Copyright 2026 The MathWorks, Inc.

----

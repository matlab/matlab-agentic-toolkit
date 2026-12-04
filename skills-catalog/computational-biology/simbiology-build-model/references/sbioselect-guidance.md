# Selecting Components with sbioselect

`sbioselect(obj, "Type", type, "Name", name, ...)` searches `obj` and
everything below it. In a hierarchy that includes every submodel.

## Matching on properties

- `'Where'` takes a property name. A property path such as `'Parent.Name'`
  silently matches nothing. Dotted *values* are fine:
  ```matlab
  q = sbioselect(top, "Where", "FullyQualifiedName", "==", "Top.A.Blood.Drug");
  ```
- To find species in particular compartments, select the compartments first,
  then call `sbioselect` on the compartment handles:
  ```matlab
  bloodComps = sbioselect(model, "Name", "Blood", "Type", "compartment");
  drugInBlood = sbioselect(bloodComps, "Name", "Drug", "Type", "species");
  ```
- Tags (R2026b+): `sbioselect(model, "Where", "Tags", "contains", "PK")`.
  R2026a: `sbioselect(model, 'Tag', 'PK')`.

## What a search returns

- `sbioselect(model, "Type", "parameter")` returns reaction-scoped parameters
  too. Keep only model-scoped ones with
  `params(arrayfun(@(p) isa(p.Parent, "SimBiology.Model"), params))`.
- The model type is `'sbiomodel'`, not `'model'`.
  `sbioselect(m, "Type", "sbiomodel")` includes `m` itself.
- List equivalence sets with `m.EquivalenceSets`, not `sbioselect`.
- `sbioselect` returns an empty array when nothing matches, without a warning.
  Check `isempty` before you use the result.

----

Copyright 2026 The MathWorks, Inc.

----

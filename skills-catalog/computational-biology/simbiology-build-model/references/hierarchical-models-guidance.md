# Hierarchical Models: Submodels and Equivalence Sets (R2026b+)

Compose models from reusable submodels, and mark quantities in different
submodels as equivalent when they represent the same state. Each submodel is a
complete model that you can develop, simulate and reuse on its own.

## Creating a Model Hierarchy

```matlab
parentModel = sbiomodel("PBPK");

% Add organ submodels
liverModel = addmodel(parentModel, "Liver submodel");
kidneyModel = addmodel(parentModel, "Kidney submodel");
brainModel = addmodel(parentModel, "Brain submodel");

% Nested hierarchy (submodel within submodel)
giTract = addmodel(parentModel, "GI Tract");
smallIntestine = addmodel(giTract, "Small Intestine");

% Each submodel is a full model — add components normally
c1 = addcompartment(liverModel, "Venous Blood");
c2 = addcompartment(kidneyModel, "Venous Blood");
addspecies(c1, "Drug");
addspecies(c2, "Drug");
```

Within one model, compartments, parameters and submodels share one set of
names. A model can't have a compartment or parameter with the same name as one
of its submodels, so name the compartment differently (for example `Liver`
submodel, `LiverBlood` compartment).

## Equivalence Sets

An equivalence set marks quantities in different submodels as equivalent. In
simulation they are the same state.

The set's resolved quantity is used only for:

- `Value` (the initial value), `Units`, `Constant`, and for species
  `BoundaryCondition`
- the compartment volume of a species, taken from the resolved species'
  compartment (which may itself be in an equivalence set and resolve the same
  way)
- variants: a variant entry changes the `Value` only of the component it names,
  so it has an effect only when that component is the resolved quantity

Everything else applies to all the equivalent quantities:

- the dynamics of every equivalent quantity (reactions, rules) are combined
- a dose that targets any equivalent quantity is applied to the shared state

```matlab
% Find all "Venous Blood" compartments across submodels
venousComps = sbioselect(parentModel, "Name", "Venous Blood", "Type", "compartment");

% Create equivalence set
eqVenous = addequivalence(parentModel, venousComps);

% Optionally choose the resolved quantity
eqVenous.ResolvedQuantity = c1;
```

### Compartment equivalence does NOT propagate to species

Making compartments equivalent does NOT automatically make their species
equivalent. Create separate equivalence sets for the species:

```matlab
% Find Blood compartments, then select Drug species from them
bloodComps = sbioselect(parentModel, "Name", "Blood", "Type", "compartment");
drugInBlood = sbioselect(bloodComps, "Name", "Drug", "Type", "species");
eqDrug = addequivalence(parentModel, drugInBlood);
```

See `references/sbioselect-guidance.md` for selecting components in a
hierarchy.

### Equivalence set rules

- All quantities must be the same type (all compartments, all species, or all parameters)
- Each quantity must be in a different model within the hierarchy
- Reaction-scoped parameters are not supported
- If you do not set `ResolvedQuantity`, SimBiology picks the quantity from the highest model, and on a tie the first sibling in the parent's `Models`
- `add` and `merge` keep the set's existing resolved quantity. Set it again if a new quantity should be the resolved quantity

### Resolved quantities are per model scope

The same equivalence has one set object at each model scope it spans. The set
at the top-level model has all the equivalent quantities, and its
`ResolvedQuantity` is the one used when you simulate the whole model. The set
at a submodel's scope has only the equivalent quantities in that submodel's
subtree, and its `ResolvedQuantity` is the one used when you simulate that
submodel. Setting `ResolvedQuantity` at one scope doesn't change it at any
other scope, above or below.

To get the set for a scope, start from a quantity in it and name the model
scope (the default is the top-level model). You can also walk `SubSets` and
`SuperSet`.

```matlab
q = sbioselect(top, "Where", "FullyQualifiedName", "==", "Top.PK.Central.Drug");
eqSet = getEquivalenceSet(q, top);   % set used when simulating top
eqSet.ResolvedQuantity = q;
```

Set it again at each model scope you plan to simulate on its own.

## EquivalenceSet Properties and Methods

| Property | Purpose |
|----------|---------|
| `Quantities` | Array of equivalent quantities |
| `ResolvedQuantity` | Quantity whose `Value`, `Units`, `Constant` (and species `BoundaryCondition` and compartment volume) are used in simulation. See "Equivalence Sets" above |
| `ModelScope` | Model the set is defined in |
| `SubSets` | The same equivalence at each child submodel's scope (one level down) |
| `SuperSet` | The same equivalence at the parent model's scope (one level up; empty at the top-level model) |

| Method | Purpose |
|--------|---------|
| `eqSet = getEquivalenceSet(q, model)` | Set containing quantity `q` at the scope of `model` (empty if none) |
| `eqSet = add(eqSet, quantities)` | Add quantities to the set |
| `eqSet = remove(eqSet, quantities)` | Remove quantities from the set. A set left with fewer than two quantities is deleted |
| `eqSet = merge(eqSet, otherSets)` | Merge other sets into this one |
| `newSet = split(eqSet, quantities)` | Move two or more `quantities` out into a new equivalence set. To take out one quantity, use `remove` |
| `delete(eqSet)` | Delete the equivalence set |

## Navigating the Hierarchy

```matlab
parentModel.Models              % child submodels
sbioselect(parentModel, "Type", "sbiomodel", "Name", "Liver")  % Type is 'sbiomodel', not 'model'
submodel.TopLevelModel          % root model in hierarchy
submodel.Parent                 % parent model or sbioroot
parentModel.EquivalenceSets     % all equivalence sets on this model
```

## References in a Hierarchy

Components can be referred to by three kinds of name:

| Name | Example | What it is |
|------|---------|------------|
| Name | `Drug` | The component's `Name` |
| Qualified name | `Central.Drug` | The name, qualified by the compartment for a species in a model with more than one compartment |
| Fully qualified name (FQN) | `PBPK.[Liver submodel].Blood.Drug` | The full path from the top-level model (`FullyQualifiedName`) |

FQNs put brackets around names with spaces or special characters:

```matlab
liverModel.FullyQualifiedName
% ans = 'PBPK.[Liver submodel]'

smallIntestine.FullyQualifiedName
% ans = 'PBPK.[GI Tract].[Small Intestine]'
```

Where to use each:

- **Expressions** (reactions, rules, events, observables): qualified names. An
  expression can refer only to components of the model that owns it.
- **Doses** (`TargetName`, and parameter names in `Amount`, `Interval`,
  `RepeatCount`, `Rate`), **variant entries** and **`StatesToLog`**: FQNs.
  These can refer to components anywhere in the hierarchy.

References in doses, variants and `StatesToLog` resolve from the model you
simulate (the model scope), not the model that owns them:

- A reference outside the simulated model's scope is invalid, as if it named a
  component that doesn't exist. For example, a submodel dose that targets a
  top-level species is invalid when you simulate the submodel.
- A name that isn't fully qualified can resolve to a different component than
  you meant. If the top-level model and a submodel both have `Central.Drug`, a
  submodel variant entry for `Central.Drug` changes the top-level
  `Central.Drug` when you simulate the top-level model.

Always use FQNs in doses, variants and `StatesToLog` in a hierarchical model.

```matlab
dose = getdose(pk, "Maintenance");           % RepeatDose owned by submodel Top.PK
dose.TargetName = "Top.PK.Central.Drug";
dose.Amount = "Top.PK.doseAmount";           % RepeatDose only (also Interval, RepeatCount, Rate); ScheduleDose values must be numeric
v = addvariant(top, "FastElim");
addcontent(v, {"parameter", "Top.PK.ke", "Value", 1});
sbiosimulate(top, getconfigset(top, "active"), v, dose);
```

- A dose whose target or amount parameter isn't fully qualified fails to
  compile, because it can't be resolved from the simulated model. Correct the
  dose the model owns (as `getdose` returns it, shown above), not a copy you
  pass to `sbiosimulate`. Otherwise the saved project keeps the broken dose.
- A variant entry that isn't fully qualified only warns ("Could not find an
  object of type ...") and is skipped. Treat that warning as an error.
- Variants and doses owned by a submodel aren't applied when you simulate the
  parent, even if they're active. Pass them in explicitly to `sbiosimulate`.
- `StatesToLog` accepts only resolved quantities.

**Reactions in the parent model:** like any reaction, a reaction added to the
parent that names compartments or species it doesn't have (for example
`Central.Drug <-> Peripheral.DrugP`) creates them in the parent. They are new
objects, not the submodel's. Mark each one equivalent to its submodel
counterpart, or add the reaction to the submodel instead.

## Moving and Copying Submodels

```matlab
% Move submodel to a different parent (use the returned handle)
submodel = move(submodel, newParent);

% Duplicate a submodel inside its own parent (always a name conflict)
dup = copyobj(submodel, submodel.Parent, "force");  % named e.g. Liver_1
dup.Name = "LiverB";

% Copy a model into a hierarchy
copied = copyobj(sourceModel, targetParent);

% Move a submodel to the top level (SimBiology root)
submodel = move(submodel, sbioroot);
```

Moving a top-level model into a hierarchy, or moving a submodel within its
hierarchy, moves the same object. Moving a submodel from one hierarchy to
another deletes the original and returns a copy. Always use the object `move`
returns.

On a name conflict, `move` and `copyobj` error by default. Add `'force'`
to auto-rename instead (e.g. `A` becomes `A_1`). A copy isn't in any
equivalence set; `add` its quantities to the existing sets. Moving a submodel
out of a parent removes its quantities from the parent's equivalence sets, and
a set left with fewer than two quantities is deleted.

After moving or copying a submodel, fully qualified names in variant entries
keep the old prefix and are skipped (with a warning). Replace the old prefix
with the submodel's new one. This works only for entries that use FQNs,
another reason to use them:

```matlab
oldPrefix = string(submodel.FullyQualifiedName);   % before the move
submodel = move(submodel, newParent);
for i = 1:numel(v.Content)
    v.Content{i}{2} = char(replace(string(v.Content{i}{2}), oldPrefix, submodel.FullyQualifiedName));
end
```

## Finding Quantities to Mark Equivalent

There's no public function for matching quantities across submodels. List the
candidates, keep the ones the request means, then create or extend the sets.

```matlab
params = sbioselect(parent, "Type", "parameter");
params = params(arrayfun(@(p) isa(p.Parent, "SimBiology.Model"), params));  % reaction-scoped can't be equivalent
quantities = [sbioselect(parent, "Type", "compartment"); sbioselect(parent, "Type", "species"); params];
inSet = arrayfun(@(q) ~isempty(getEquivalenceSet(q, parent)), quantities);
table(string(get(quantities, {"Type"})), string(get(quantities, {"FullyQualifiedName"})), inSet, ...
    VariableNames=["Type" "FullyQualifiedName" "InSet"])
```

- Match only quantities of the same type, and match species by compartment and
  name (`Blood.Drug`), not by name alone. A parameter named `B.A` is not
  species `A` in compartment `B`.
- The same name doesn't always mean the same state. Check `Notes`, `Units` and
  the reactions that use each quantity. Leave out quantities the model intends
  to keep local to their submodel, and anything the request excludes.
- If a quantity is already in a set, `add` its matches to that set, or `merge`
  sets, instead of creating a new one.
- A set holds at most one quantity from each model. If a match would put two
  quantities from the same submodel into one set (because one of them is
  already equivalent to a differently named quantity), don't force it. Report
  the conflict.
- Then set resolved quantities.

## Assembling Submodels Built on Their Own

These apply when you combine models that were each built and simulated as
standalone models before becoming submodels.

- Bring models in from another project with `copyobj(model, parent)` or
  `move(model, parent)`. If their configsets differ from the parent's, MATLAB
  warns about an inconsistent configuration set; `updateConfigsets` (below)
  can align them.
- Make a configuration variant permanent with `commit(variant, model)`.
- A model built to run alone may have rules that stand in for inputs the
  parent will provide, for example a repeated assignment that sets its blood
  concentration. Once the parent supplies that quantity through an
  equivalence, deactivate the stand-in rule (`rule.Active = false`).
  Otherwise `verify` fails with "is specified by more than one assignment rule".

## Aligning Submodel Configsets (optional)

Simulating a model uses only that model's configset, so submodel configsets
matter only when you simulate a submodel on its own. `updateConfigsets` copies
only `SolverType` and the compile options (`UnitConversion`,
`DimensionalAnalysis`, `DefaultSpeciesDimension`) to every descendant:

```matlab
cs = getconfigset(parentModel, 'active');
cs.SolverType = 'ode15s';
cs.CompileOptions.UnitConversion = true;

% Propagate to all descendant models
changes = updateConfigsets(parentModel, cs);

% Preview changes without applying
changes = updateConfigsets(parentModel, cs, DryRun=true);
```

`updateConfigsets` returns a table with columns: `Model`,
`Property`, `OriginalValue`, `NewValue`.

To align anything else (`StopTime`, `TimeUnits`, solver tolerances, ...), set
it on each model's configset:

```matlab
for m = sbioselect(parentModel, "Type", "sbiomodel")'
    sub = getconfigset(m, 'active');
    sub.StopTime = cs.StopTime;
    sub.TimeUnits = cs.TimeUnits;
end
```

## PBPK Workflow (Typical Pattern)

```matlab
% 1. Create parent and organ submodels
pbpk = sbiomodel("PBPK");
liver = addmodel(pbpk, "Liver");
kidney = addmodel(pbpk, "Kidney");
gut = addmodel(pbpk, "Gut");

% 2. Build each organ's internal dynamics
cLiver = addcompartment(liver, "Tissue", 1.5);
addspecies(cLiver, "Drug", 0);
addcompartment(liver, "Blood", 0.25);
addspecies(liver.Compartments(2), "Drug", 0);
% ... reactions for tissue partitioning, metabolism, etc.

% 3. Add Blood compartments to the other organs
addcompartment(kidney, "Blood", 0.2);
addspecies(kidney.Compartments(1), "Drug", 0);
addcompartment(gut, "Blood", 0.15);
addspecies(gut.Compartments(1), "Drug", 0);

% 4. Mark the organs' Blood compartments as equivalent
bloodComps = sbioselect(pbpk, "Name", "Blood", "Type", "compartment");
eqBlood = addequivalence(pbpk, bloodComps);

% 5. Mark their Drug species as equivalent (select from the Blood compartment handles)
drugInBlood = sbioselect(bloodComps, "Name", "Drug", "Type", "species");
eqDrug = addequivalence(pbpk, drugInBlood);
```

## Model Cleanup

Use `findUnusedComponents(model)` to find species, parameters and
compartments that nothing in the model uses (no reaction, rule, event or
equivalence set refers to them). It's useful after reorganizing a hierarchy.

## Simulation Notes

- `sbiosimulate` returns a 4th output for hierarchical models: `fullyQualifiedNames`
- You can simulate any model in the hierarchy (not just top-level) — equivalence
  sets owned by that model and its descendants are used; ancestor-only sets are not
- After changing submodel values or running with a variant, call `verify(model)`
  before the next `sbiosimulate`

## Diagrams of Submodels

- Submodel blocks take `simbio.diagram.getBlock/setBlock(submodel, 'Position', [x y w h])`.
  A copied-in submodel lands at a default spot (300x300).
- `checkDiagramLayout` flags submodel blocks that overlap any other block (`nSubmodelOverlap`) and connection lines that cross them (`nLineThrough`). `repositionAllReactions` doesn't move submodel blocks; set their positions yourself.

----

Copyright 2026 The MathWorks, Inc.

----

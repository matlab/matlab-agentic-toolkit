# App Lifecycle Guidance

Detailed patterns for managing the SimBiology Model Builder and Model
Analyzer desktop apps, including switching models, coordinating both
apps, and session cleanup.

---

## Builder and Analyzer Can Coexist

You do NOT need to close one to open the other. Use the Builder for
diagrams and the Analyzer for simulation/plotting.

---

## Switching Models in the Builder

When the Builder is already open and you need a DIFFERENT model:

1. **STOP and ask the user** if they want to save the current model as
   `.sbproj` before closing. Closing triggers a copy-back that can lose
   in-flight edits.
2. If yes: `saveViaBuilder('name.sbproj')` (preserves diagram styling)
3. Close the Builder: `closeSimBiologyApps("builder"); pause(1);`
4. Reopen: `simBiologyModelBuilder(newModel);` (if the Analyzer is open, use the no-argument form below)

---

## No-Argument Warning

`simBiologyModelBuilder()` with no arguments opens the UI but does NOT
associate a model with a diagram. All `simbio.diagram.setBlock()` calls
will fail with an error saying the model has no diagram. Always pass
the model explicitly the first time.

**Exception:** When the Analyzer is already open, you cannot pass a model
argument. In that case, call `simBiologyModelBuilder()` without arguments
and the Builder will connect to the model already on sbioroot.

---

## Closing the Builder

```matlab
closeSimBiologyApps("builder");   % returns "builder" if it was open
```

---

## Opening and Closing the Analyzer

```matlab
% Open
if isAppOpen('builder')
    simBiologyModelAnalyzer();          % can't pass model when Builder is open
else
    simBiologyModelAnalyzer(model);
end

% Close
closeSimBiologyApps("analyzer");
```

---

## Save/Load Diagram Preservation

| Save Method | Preserves Diagram? |
|-------------|:--:|
| `saveViaBuilder(path)` | Yes |
| `save(path, 'model')` (.mat) | No |
| Builder toolstrip Save (manual) | Yes |

| Load Method | Preserves Diagram? |
|-------------|:--:|
| `loadViaBuilder(path)` | Yes |
| `sbioloadproject` -> `simBiologyModelBuilder(model)` | No |
| Double-click `.sbproj` file | Yes |

`saveViaBuilder` uses two mechanisms:
- If the model was loaded from a file (via `loadViaBuilder`), it clicks
  the Builder's toolstrip save button.
- If the model was created programmatically (no file association), it
  uses `SimBiology.internal.Project` to save model + diagram directly.

---

## Cleaning Up

The user's session may hold models and open apps that aren't yours. Clean up
only what you created:

```matlab
builderWasOpen = isAppOpen('builder');   % before you open it
openLiveBuilder(model);
% ... work ...
if ~builderWasOpen
    closeSimBiologyApps("builder");      % close it before deleting the model it shows
end
delete(model);                           % each model you created
```

- Close an app before deleting the model it shows. Deleting the model doesn't
  close the app, so it would stay open on a model that no longer exists.
- `sbioreset` deletes every model in the session, including the user's. Use it
  only when the user asks. It doesn't close the apps either, so close them
  first (`closeSimBiologyApps()` closes both).
- `sbioroot().Models` lists the models in the session (`sbioroot` needs `()`
  before indexing).


----

Copyright 2026 The MathWorks, Inc.

----

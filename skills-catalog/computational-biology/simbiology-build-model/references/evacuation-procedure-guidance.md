# Evacuation Procedure

> **This is a last-resort recovery procedure, NOT a standard build
> strategy.** For new models, always use `addAndPositionCompartment` to
> build one compartment at a time. Only use evacuation when rearranging
> an **existing** model where compartments must swap positions or change
> sizes.

The diagram API enforces constraints in real time: a species can never
be moved outside its parent compartment, and compartments cannot overlap
other compartments or species. Moving a compartment carries its species
with it, so species never need to be staged separately. Reaction nodes
do not block compartment moves, but staging them keeps lines out of the way.

**For rearrangements involving multiple compartments, follow this
4-phase procedure:**

## Phase 1: Move all reaction nodes to a staging area

```matlab
allRxns = model.Reactions;
for i = 1:numel(allRxns)
    try
        simbio.diagram.setBlock(allRxns(i), 'Position', ...
            [55000 + mod(i-1,20)*30, floor((i-1)/20)*30, 15, 15]);
    catch
    end
end
```

## Phase 2: Move all compartments (with their species) to a staging area

Spread compartments apart so none overlap at their final positions:

```matlab
allComps = model.Compartments;
for i = 1:numel(allComps)
    try
        simbio.diagram.setBlock(allComps(i), 'Position', ...
            [60000, (i-1)*300, 200, 200]);
    catch e
        fprintf('Comp %s: %s\n', allComps(i).Name, e.message);
    end
end
```

## Phase 3: Position at final locations

Now place compartments at their final positions (no overlap conflicts),
then place species inside at planned coordinates, then reactions:

```matlab
% 1. Position compartments at final locations
comp = sbioselect(model, 'Type', 'compartment', 'Name', 'Central');
simbio.diagram.setBlock(comp, 'Position', [x y width height]);

% 2. Position species inside compartment at planned coordinates
simbio.diagram.setBlock(species(1), 'Position', [x+40, y+30, 50, 16]);
simbio.diagram.setBlock(species(2), 'Position', [x+140, y+30, 80, 16]);

% 3. Bring every staged reaction back (repositionAllReactions only moves
%    reactions it flags, and does nothing above 400 blocks)
for r = model.Reactions'
    pos = computeSafeReactionPosition(model, r);
    simbio.diagram.setBlock(r, 'Position', pos);
end
if numel(model.Species) + numel(model.Reactions) <= 400
    repositionAllReactions(model);
end
```

If you don't have specific planned coordinates for species, use the
**equal-distribution** formula — it produces uniform margins and
inter-species gaps even when species have different widths:

```matlab
species = comp.Species;
n = numel(species);
% Scale width by name length: <=5 chars → 50, 6-12 → 100, 13+ → 130
widths = arrayfun(@(s) 50 + 50*(length(s.Name)>5) + 30*(length(s.Name)>12), species);
totalW = sum(widths);
gap = (width - totalW) / (n + 1);  % equal margins and inter-species gaps
sx = x + gap;
sy = y + round(height/2) - 8;
for i = 1:n
    simbio.diagram.setBlock(species(i), 'Position', [round(sx) round(sy) widths(i) 16]);
    sx = sx + widths(i) + gap;
end
```

### Two-row layout (4+ species per compartment)

When a compartment contains 4 or more species, split them into two rows
by role (e.g., free species in row 1, complexes in row 2). Apply
equal-distribution to each row independently:

```matlab
% Split species into two groups by role
r1Names = {'ADC','Ab','FcRn'};          r1Widths = [50, 50, 50];
r2Names = {'ADC_FcRn','Ab_FcRn','Payload'}; r2Widths = [100, 100, 100];

% Center two rows vertically in compartment
rowGap = 60;  % vertical gap between rows
contentH = 16 + rowGap + 16;
topMargin = round((height - contentH) / 2);

% Row 1
gap1 = (width - sum(r1Widths)) / (numel(r1Widths) + 1);
sx = x + gap1;
sy = y + topMargin;
for i = 1:numel(r1Names)
    sp = comp.Species(strcmp({comp.Species.Name}, r1Names{i}));
    simbio.diagram.setBlock(sp, 'Position', [round(sx) round(sy) r1Widths(i) 16]);
    sx = sx + r1Widths(i) + gap1;
end

% Row 2
gap2 = (width - sum(r2Widths)) / (numel(r2Widths) + 1);
sx = x + gap2;
sy = y + topMargin + 16 + rowGap;
for i = 1:numel(r2Names)
    sp = comp.Species(strcmp({comp.Species.Name}, r2Names{i}));
    simbio.diagram.setBlock(sp, 'Position', [round(sx) round(sy) r2Widths(i) 16]);
    sx = sx + r2Widths(i) + gap2;
end
```

**Sizing rule:** Compartments with two rows of species need at least
**160 px height** to avoid crowding. Use `height = contentH + 2*topMargin`
where `topMargin >= 30` and `rowGap >= 50`.

## Phase 4: Verify no blocks are stranded

After placing all blocks at final positions, scan every block to ensure
none were left behind at staging coordinates (>= 2500 px from layout
center):

```matlab
threshold = 2500;
allComps = model.Compartments;
compPositions = zeros(numel(allComps), 2);
for i = 1:numel(allComps)
    p = simbio.diagram.getBlock(allComps(i), 'Position');
    compPositions(i,:) = [p(1) p(2)];
end
layoutCenter = mean(compPositions, 1);

% Check reactions
for i = 1:numel(model.Reactions)
    p = simbio.diagram.getBlock(model.Reactions(i), 'Position');
    dist = sqrt((p(1)-layoutCenter(1))^2 + (p(2)-layoutCenter(2))^2);
    if dist > threshold
        fprintf('STRANDED: Reaction %d at [%d %d]\n', i, p(1), p(2));
    end
end

% Check species
for i = 1:numel(model.Species)
    p = simbio.diagram.getBlock(model.Species(i), 'Position');
    if iscell(p), p = p{1}; end  % split (cloned) species return a cell
    dist = sqrt((p(1)-layoutCenter(1))^2 + (p(2)-layoutCenter(2))^2);
    if dist > threshold
        fprintf('STRANDED: Species %s at [%d %d]\n', model.Species(i).Name, p(1), p(2));
    end
end
```

**Fix stranded blocks immediately** — `setBlock` stranded reactions to
the position `computeSafeReactionPosition` returns, and reposition stranded species inside their
parent compartment.

## When evacuation is needed vs not needed

- **Needed:** Rearranging an existing model where multiple compartments
  must swap positions or change sizes.
- **NOT needed — initial construction:** Use `addAndPositionCompartment`
  to build one compartment at a time with correct positions from the start.
- **Not needed:** Moving a single compartment, adding new blocks to an
  existing layout, small position adjustments.


----

Copyright 2026 The MathWorks, Inc.

----

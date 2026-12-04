# RNA-Seq Differential Expression Pipeline

## Workflow Steps

The standard RNA-Seq DE pipeline in the Bioinformatics Toolbox:

1. **Count** reads per gene with `featurecount`
2. **Test** for differential expression with `rnaseqde` (or `nbintest`)
3. **Visualize** results with volcano plots, MA plots, variance diagnostics

## featurecount

Counts reads mapped to genomic features from BAM/SAM files using a GTF annotation.

**Basic usage:**

```matlab
% Single sample
singleCounts = featurecount("annotation.gtf", "sample.bam");

% Multiple samples in one call (preferred)
samFiles = ["ctrl1.bam", "ctrl2.bam", "treat1.bam", "treat2.bam"];
[countTable, summaryTable] = featurecount("annotation.gtf", samFiles);
```

**Output:** `countTable` is a MATLAB table with variables `ID`, `Reference`, then one count column per input file (no RowNames, so counts start at column 3). `summaryTable` shows assigned/unassigned read counts.

**Key parameters:**

| Parameter | Purpose | Default |
|-----------|---------|---------|
| `Feature` | GTF feature type to count | `"exon"` |
| `Metafeature` | Attribute to group by | `"gene_id"` |
| `Summarization` | Summarize at metafeature level | `true` |
| `StrandSpecificity` | Protocol strand awareness | `"unstranded"` |
| `MinOverlap` | Min bases overlapping feature | `1` |
| `MinMappingQuality` | Min MAPQ to count a read | `0` |
| `CountMultiMapped` | How to handle multi-mappers | `"primary"` |
| `CountMultiOverlap` | Count reads hitting multiple features | `false` |
| `OverlapMethod` | Read-to-feature assignment | `"partial"` |

**Multi-mapping options for `CountMultiMapped`:**

| Value | Behavior |
|-------|----------|
| `"primary"` (default) | Count only primary alignment |
| `"none"` | Discard multi-mapped reads entirely |
| `"all"` | Count read for each mapped location |

## rnaseqde (R2021b+)

One-call differential expression: negative binomial test + FDR correction.

```matlab
% countTable from featurecount (table with gene IDs + count columns)
% Specify which columns are condition 1 vs condition 2
% IDColumns carries gene IDs into the output (otherwise dropped)
diffTable = rnaseqde(countTable, 3:5, 6:8, IDColumns="ID");
```

**Output columns:** `ID` (via `IDColumns`), `Mean1`, `Mean2`, `Log2FoldChange` = log2(Mean2/Mean1) (positive = higher in the second group; can be ±Inf/NaN when a mean is 0), `PValue`, `AdjustedPValue`.

**Parameters:**

| Parameter | Purpose | Default |
|-----------|---------|---------|
| `VarianceLink` | Mean-variance relationship | `"local"` |
| `FDRMethod` | Multiple testing correction: `"bh"` or `"storey"` | `"bh"` (Benjamini-Hochberg) |
| `IDColumns` | Columns to carry forward from input | — |

**Variance link options:**

| Value | When to use |
|-------|-------------|
| `"local"` (default) | Most RNA-Seq experiments; fits local regression. Warns below ~100 genes; consider `"constant"` or `"identity"` for small gene sets |
| `"constant"` | One dispersion shared by all genes (variance = mean + constant × mean²); for small gene sets |
| `"identity"` | When variance equals mean (Poisson-like) |

## nbintest (lower-level)

Use when you need more control than `rnaseqde` provides.

```matlab
% Separate count matrices (genes x samples)
ctrlCounts = countTable{:, 3:5};
treatCounts = countTable{:, 6:8};

% Run test
testResult = nbintest(ctrlCounts, treatCounts, ...
    VarianceLink="LocalRegression");

% Access results
pvals = testResult.pValue;

% Diagnostic: check variance-mean relationship
plotVarianceLink(testResult);
plotChiSquaredFit(testResult);
```

**NegativeBinomialTest object properties:**

| Property | Content |
|----------|---------|
| `pValue` | Per-gene p-values |
| `VarianceLink` | Link type used |
| `PooledVariance` | Whether variance was pooled |
| `SizeFactors` | Library size normalization factors |

## Why Negative Binomial (Not t-test)

RNA-Seq count data has:
- **Discrete values** (integers, not continuous)
- **Overdispersion** (variance > mean, unlike Poisson)
- **Mean-variance relationship** (high-count genes have higher variance)

A t-test assumes normally distributed continuous data with homogeneous variance. It underestimates variability for low-count genes and overestimates significance, producing false positives.

`nbintest` models the overdispersion explicitly and shares information across genes (local regression) to get stable variance estimates even with few replicates (n=2-3).

## Visualization Patterns

```matlab
% Volcano plot from rnaseqde output
figure;
scatter(diffTable.Log2FoldChange, -log10(diffTable.AdjustedPValue), 36, "filled");
xlabel("Log_2 Fold Change");
ylabel("-log_{10} Adjusted P-value");
title("Volcano Plot");
xline([-1 1], "--r");
yline(-log10(0.05), '--b');

% MA plot (mean expression vs fold change)
figure;
meanExpr = (diffTable.Mean1 + diffTable.Mean2) / 2;
scatter(log2(meanExpr + 1), diffTable.Log2FoldChange, 36, "filled");
xlabel("Log_2 Mean Expression");
ylabel("Log_2 Fold Change");
title("MA Plot");
yline(0, '-k');

% Variance-mean diagnostic (nbintest only)
plotVarianceLink(testResult);
```

Note: `mairplot` and `mavolcanoplot` are designed for microarray data (raw intensity matrices), not RNA-Seq DE results tables. Use manual plotting for `rnaseqde` output.

## Complete Pipeline Example

```matlab
% 1. Count reads
samFiles = ["ctrl_1.bam", "ctrl_2.bam", "ctrl_3.bam", ...
            "treat_1.bam", "treat_2.bam", "treat_3.bam"];
[countTable, summary] = featurecount("genes.gtf", samFiles);

% 2. Check assignment rates
disp(summary);

% 3. Differential expression (use variable names or numeric indices)
% IDColumns carries gene IDs into the DE table; featurecount counts start at col 3
diffTable = rnaseqde(countTable, 3:5, 6:8, IDColumns="ID");

% 4. Filter significant genes
sigGenes = diffTable(diffTable.AdjustedPValue < 0.05 & ...
                     abs(diffTable.Log2FoldChange) > 1, :);
fprintf("Significant DE genes: %d\n", height(sigGenes));

% 5. Volcano plot
figure;
scatter(diffTable.Log2FoldChange, -log10(diffTable.AdjustedPValue), 36, "filled");
xlabel("Log_2 Fold Change");
ylabel("-log_{10} Adjusted P-value");
title("Volcano Plot");
xline([-1 1], "--r");
yline(-log10(0.05), '--b');
```

----

Copyright 2026 The MathWorks, Inc.

----

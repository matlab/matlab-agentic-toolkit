# Pipeline Block Library

Requires R2023a or later (`bioinfo.pipeline.Pipeline` and the `bioinfo.pipeline.block.*` classes). For wiring, running, debugging, and port names, use the `matlab-build-biopipeline` skill, or query ports at runtime with `fieldnames(b.Inputs)` and `fieldnames(b.Outputs)`.

## Available Blocks by Workflow

| Workflow | Blocks | Notes |
|----------|--------|-------|
| NGS read QC | `SeqTrim`, `SeqFilter`, `SeqSplit` (demultiplex by barcode) | |
| Alignment | `Bowtie2`, `Bowtie2Build`, `BwaIndex`, `BwaMEM` | Require Bowtie 2 / BWA support packages |
| BLAST (local databases) | `BLASTN`, `BLASTP`, `BLASTX`, `TBLASTN`, `TBLASTX`, `MakeBlastDatabase` | Require BLAST+ support package; run `MakeBlastDatabase` first to build the database from FASTA |
| RNA-Seq quantification | `FeatureCount`, `Cufflinks`, `CuffDiff`, `CuffMerge`, `CuffNorm`, `CuffQuant`, `CuffCompare` | Cuff* blocks require the Cufflinks support package |
| Data access | `SRAFasterqDump`, `SRASAMDump`, `FileChooser` | SRA blocks require SRA Toolkit support package; `FileChooser` has no inputs, set its `Files` property (absolute paths) |
| Utilities | `BamSort`, `SamSort`, `Concatenate`, `Load`, `Save`, `GenomicsViewer`, `UserFunction` | |

## Usage Pattern

```matlab
P = bioinfo.pipeline.Pipeline;

% Keep block handles; P.Blocks is an array, not a struct keyed by name
trimB = bioinfo.pipeline.block.SeqTrim;
filtB = bioinfo.pipeline.block.SeqFilter;
inB = bioinfo.pipeline.block.FileChooser;
addBlock(P, [trimB filtB inB], ["Trim", "Filter", "Input"]);   % names are positional

% Configure block options
trimB.Options.Method = "MeanQuality";
trimB.Options.Threshold = 20;
trimB.Options.WindowSize = 5;
filtB.Options.Method = "MinLength";
filtB.Options.Threshold = 50;

% Connect blocks
connect(P, "Input", "Trim", ["Files", "FASTQFiles"]);
connect(P, "Trim", "Filter", ["TrimmedFASTQFiles", "FASTQFiles"]);

% Set input and run
inB.Files = fullfile(pwd, "reads_R1.fastq");
run(P);
T = processTable(P);           % Block failures don't throw; check Status/RunErrors
res = P.results("Filter");      % Dot-notation avoids shadowing by a variable named results
```

## When to Use Pre-made Blocks vs UserFunction

| Scenario | Use |
|----------|-----|
| Standard QC/alignment/counting workflow | Pre-made block (e.g., `SeqTrim`, `FeatureCount`) |
| Custom analysis step (e.g., DE visualization) | `UserFunction` wrapping your function |
| Function with pre-made block equivalent | Always prefer the pre-made block |

Pre-made blocks handle file I/O, parallelization, and error reporting consistently. `UserFunction` is for steps where no pre-made block exists.

## Block Options

Each pre-made block has an `Options` property with the same algorithm parameters as the standalone function (Method, Threshold, WindowSize, Encoding, OutputSuffix, ...). File-management options (`OutputDir`, `OverWrite`, `UseParallel`) are not block options and error if set; the pipeline manages output locations. UserFunction blocks have no `Options`:

```matlab
% These are equivalent:
% Standalone:
seqtrim("reads.fastq", Method="MeanQuality", Threshold=20, WindowSize=5);

% Pipeline block:
b = bioinfo.pipeline.block.SeqTrim;
b.Options.Method = "MeanQuality";
b.Options.Threshold = 20;
b.Options.WindowSize = 5;
```

----

Copyright 2026 The MathWorks, Inc.

----

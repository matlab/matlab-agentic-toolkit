# NGS QC Functions Reference

## seqqcplot

Generate quality control plots directly from FASTQ files. No need to parse quality strings manually.

**Syntax:**

```matlab
% TEMPLATE — not executable
seqqcplot(fastqFile)                    % Default: Summary plot
seqqcplot(fastqFile, type)              % Specific plot type
seqqcplot(fastqFile, type, encoding)    % Specify quality encoding
H = seqqcplot(___, Name=Value)          % With options, return figure handle
```

**Plot types:**

| Type | What it shows |
|------|--------------|
| `"Summary"` (default) | Combined overview panel |
| `"QualityBoxplot"` | Per-position quality score boxplot |
| `"CompositionLine"` | Per-position base composition (line) |
| `"CompositionBar"` | Per-position base composition (stacked bar) |
| `"QualityDistribution"` | Distribution of mean quality per read |
| `"GCDistribution"` | GC content distribution |
| `"LengthDistribution"` | Read length distribution |

**Name-Value options:**

| Option | Purpose | Default |
|--------|---------|---------|
| `MeanQuality` | Minimum average base quality per read; reads below are excluded from the plot | `-Inf` |
| `MinLength` | Minimum length threshold | `0` |
| `BasePositions` | Restrict to position range `[start end]` | `[1 Inf]` |

**Input types:** FASTQ file path (string), BioMap object, or BioRead object.

## seqtrim

Trim sequences based on quality criteria. Operates on FASTQ files, outputs trimmed FASTQ files.

**Syntax:**

```matlab
% TEMPLATE — not executable
seqtrim(fastqFile)
[outFiles, nTrimmed, nUntrimmed] = seqtrim(fastqFile, Name=Value)
```

**Methods:**

| Method | Behavior | Threshold meaning |
|--------|----------|-------------------|
| `"MaxNumberLowQualityBases"` (default) | Scan 5'→3'; truncate before the first window with > maxCount low-quality bases | `[maxCount minQuality]`, default `[0 10]`; bases below `minQuality` are low quality |
| `"MaxPercentLowQualityBases"` | Same, with a percentage limit | `[maxPercent minQuality]` |
| `"MeanQuality"` | Same scan; truncate before the first window with mean quality < threshold | Phred quality score |
| `"BasePositions"` | Hard trim to specified positions | `[start end]` vector |
| `"Termini"` | Remove fixed number of bases from ends | `[left right]` vector |

**Key options:**

| Option | Purpose | Default |
|--------|---------|---------|
| `Method` | Trimming criterion | `"MaxNumberLowQualityBases"` |
| `Threshold` | Threshold value for the method | Method-dependent |
| `WindowSize` | Sliding window size (bases) | `Inf` (running criterion from the 5' end) |
| `Encoding` | Quality encoding format | `"Illumina18"` |
| `OutputDir` | Output directory | `pwd` (current folder) |
| `OutputSuffix` | Suffix for output filename | `"_trimmed"` |
| `OverWrite` | Overwrite existing output files | `false` |

**Common patterns:**

```matlab
% Sliding window mean quality trimming (like Trimmomatic SLIDINGWINDOW)
[out, nT, nU] = seqtrim("reads.fastq", ...
    Method="MeanQuality", Threshold=20, WindowSize=4, OverWrite=true);

% Hard trim first 10 bases and last 5 bases
seqtrim("reads.fastq", Method="Termini", Threshold=[10 5], OverWrite=true);

% Trim to keep only positions 11-100
seqtrim("reads.fastq", Method="BasePositions", Threshold=[11 100], OverWrite=true);
```

## seqfilter

Filter out entire reads that don't meet quality/length criteria. Operates on FASTQ files.

**Syntax:**

```matlab
% TEMPLATE — not executable
seqfilter(fastqFile)
[outFiles, nSeqIn, nSeqOut] = seqfilter(fastqFile, Name=Value)
```

**Methods:**

| Method | Behavior | Threshold meaning |
|--------|----------|-------------------|
| `"MaxNumberLowQualityBases"` (default) | Remove reads with > maxCount low-quality bases | `[maxCount minQuality]`; bases below `minQuality` are low quality |
| `"MaxPercentLowQualityBases"` | Remove reads with > maxPercent low-quality bases | `[maxPercent minQuality]` |
| `"MeanQuality"` | Remove reads with mean quality < threshold | Phred quality score |
| `"MinLength"` | Remove reads shorter than threshold | Length in bases |

**Key options:**

| Option | Purpose | Default |
|--------|---------|---------|
| `Method` | Filtering criterion | `"MaxNumberLowQualityBases"` |
| `Threshold` | Threshold value | Method-dependent |
| `WindowSize` | Window for quality assessment | `Inf` |
| `PairedFiles` | Treat input files as paired-end | `false` |
| `WriteSingleton` | Save unpaired survivors separately | `false` |
| `Encoding` | Quality encoding | `"Illumina18"` |
| `OutputDir` | Output directory | `pwd` (current folder) |
| `OutputSuffix` | Suffix for output filename | `"_filtered"` |
| `OverWrite` | Overwrite existing output files | `false` |

**Paired-end filtering:**

When `PairedFiles=true`, both reads in a pair must pass for either to be kept. Pass files as a string array:

```matlab
[outFiles, nIn, nOut] = seqfilter(["R1.fastq", "R2.fastq"], ...
    Method="MinLength", Threshold=50, PairedFiles=true, OverWrite=true);
% outFiles contains paths to both filtered files
```

## seqsplitpe

Split *merged* paired-end reads (each read is R1 and R2 concatenated) in half into `_1`/`_2` files. Not for interleaved files (alternating R1/R2 records), where it silently produces half-length reads.

```matlab
[outFiles, N] = seqsplitpe("merged.fastq");   % creates merged_1.fastq and merged_2.fastq

% Interleaved file: de-interleave manually
r = fastqread("interleaved.fastq");
fastqwrite("reads_1.fastq", r(1:2:end));
fastqwrite("reads_2.fastq", r(2:2:end));
```

## Standard NGS QC Pipeline

The typical workflow combines all three functions:

```matlab
% 1. Assess raw data quality
seqqcplot("raw_reads.fastq", "QualityBoxplot");
seqqcplot("raw_reads.fastq", "LengthDistribution");

% 2. Trim low-quality bases
[trimFiles, nTrimmed, nUntrimmed] = seqtrim("raw_reads.fastq", ...
    Method="MeanQuality", Threshold=20, WindowSize=5, OverWrite=true);
fprintf("Trimmed: %d, Untrimmed: %d\n", nTrimmed, nUntrimmed);

% 3. Filter short reads
[filtFiles, nIn, nOut] = seqfilter(trimFiles, ...
    Method="MinLength", Threshold=36, OverWrite=true);
fprintf("Kept: %d, Removed: %d\n", nIn, nOut);

% 4. Verify improvement
seqqcplot(filtFiles, "QualityBoxplot");
```

----

Copyright 2026 The MathWorks, Inc.

----

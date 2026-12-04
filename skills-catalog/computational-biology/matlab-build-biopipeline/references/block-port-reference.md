# Block Port Reference

Port names for all pre-made blocks in `bioinfo.pipeline.block.*`. Use these exact names in `connect()` port maps.

## NGS QC & Preprocessing

### FileChooser

| Direction | Port | Type |
|-----------|------|------|
| Output | `Files` | File paths |

Constructor accepts absolute paths (relative paths error): `FileChooser(fullfile(pwd, ["file1.fastq", "file2.fastq"]))`, or wildcards with a root folder: `FileChooser("*.fastq", PathRoot=dataDir)`

### SeqTrim

| Direction | Port | Type |
|-----------|------|------|
| Input | `FASTQFiles` | FASTQ file paths |
| Output | `TrimmedFASTQFiles` | Trimmed FASTQ paths |
| Output | `NumTrimmed` | Numeric count |
| Output | `NumUntrimmed` | Numeric count |

Options: Method, Threshold, WindowSize, Encoding, OutputSuffix

### SeqFilter

| Direction | Port | Type |
|-----------|------|------|
| Input | `FASTQFiles` | FASTQ file paths |
| Output | `FilteredFASTQFiles` | Filtered FASTQ paths |
| Output | `NumFilteredIn` | Numeric count (passed) |
| Output | `NumFilteredOut` | Numeric count (failed) |

Options: Method, Threshold, WindowSize, Encoding, OutputSuffix, PairedFiles, WriteSingleton

### SeqSplit

| Direction | Port | Type |
|-----------|------|------|
| Input | `FASTQFiles` | FASTQ file paths |
| Input | `BarcodeFile` | Barcode file |
| Output | `SplitFASTQFiles` | Demuxed paths |
| Output | `NumSplit` | Numeric count |

## Alignment

### Bowtie2Build

| Direction | Port | Type |
|-----------|------|------|
| Input | `ReferenceFASTAFiles` | FASTA reference |
| Input | `IndexBaseName` | Index prefix |
| Output | `IndexBaseName` | Built index prefix |

### Bowtie2

| Direction | Port | Type |
|-----------|------|------|
| Input | `IndexBaseName` | Bowtie2 index prefix |
| Input | `Reads1Files` | Forward reads |
| Input | `Reads2Files` | Reverse reads |
| Output | `SAMFile` | Alignment output |

### BwaIndex

| Direction | Port | Type |
|-----------|------|------|
| Input | `ReferenceFASTAFile` | FASTA reference |
| Output | `IndexBaseName` | Built index prefix |

### BwaMEM

| Direction | Port | Type |
|-----------|------|------|
| Input | `IndexBaseName` | BWA index prefix |
| Input | `Reads1File` | Forward reads |
| Input | `Reads2File` | Reverse reads |
| Output | `SAMFile` | Alignment output |

### BamSort

| Direction | Port | Type |
|-----------|------|------|
| Input | `BAMFile` | Unsorted BAM |
| Output | `SortedBAMFile` | Sorted BAM |

### SamSort

| Direction | Port | Type |
|-----------|------|------|
| Input | `SAMFile` | Unsorted SAM |
| Output | `SortedSAMFile` | Sorted SAM |

## RNA-Seq

### FeatureCount

| Direction | Port | Type |
|-----------|------|------|
| Input | `GTFFile` | Gene annotation |
| Input | `GenomicAlignmentFiles` | BAM/SAM files |
| Output | `CountsTable` | Count matrix table |
| Output | `SummaryTable` | Summary statistics |

### Cufflinks

| Direction | Port | Type |
|-----------|------|------|
| Input | `GenomicAlignmentFiles` | BAM files |
| Output | `TranscriptsGTFFile` | Assembled transcripts |
| Output | `IsoformsFPKMFile` | Isoform expression |
| Output | `GenesFPKMFile` | Gene expression |
| Output | `SkippedTranscriptsGTFFile` | Skipped transcripts |

### CuffDiff

| Direction | Port | Type |
|-----------|------|------|
| Input | `GenomicAnnotationFile` | GTF annotation |
| Input | `GenomicAlignmentFiles` | BAM files |
| Output | `IsoformDiffFile` | Isoform DE |
| Output | `GeneDiffFile` | Gene DE |
| Output | `TSSDiffFile` | TSS DE |
| Output | `CDSExpDiffFile` | CDS expression |
| Output | `SplicingDiffFile` | Splicing differences |
| Output | `CDSDiffFile` | CDS DE |
| Output | `PromotersDiffFile` | Promoter DE |

### CuffMerge

| Direction | Port | Type |
|-----------|------|------|
| Input | `GenomicAnnotationFiles` | GTF files |
| Output | `MergedGTFFile` | Merged annotation |

### CuffNorm

| Direction | Port | Type |
|-----------|------|------|
| Input | `GenomicAnnotationFile` | GTF annotation |
| Input | `GenomicAlignmentFiles` | BAM files |
| Output | `IsoformFPKMFile` | Normalized isoform FPKM |
| Output | `GeneFPKMFile` | Normalized gene FPKM |
| Output | `TSSFPKMFile` | Normalized TSS FPKM |
| Output | `CDSFPKMFile` | Normalized CDS FPKM |

### CuffQuant

| Direction | Port | Type |
|-----------|------|------|
| Input | `GenomicAnnotationFile` | GTF annotation |
| Input | `GenomicAlignmentFiles` | BAM files |
| Output | `CXBFile` | Quantification file |

### CuffCompare

| Direction | Port | Type |
|-----------|------|------|
| Input | `GenomicAnnotationFiles` | GTF files |
| Output | `StatsFile` | Comparison stats |
| Output | `CombinedGTFFile` | Combined annotation |
| Output | `LociFile` | Loci information |
| Output | `TrackingFile` | Tracking data |

## BLAST

### BLASTN / BLASTP / BLASTX / TBLASTN / TBLASTX

All BLAST blocks share the same port structure:

| Direction | Port | Type |
|-----------|------|------|
| Input | `QueryFile` | Query sequence file |
| Input | `BlastDatabase` | Database path |
| Output | `BlastReport` | Results file |

### MakeBlastDatabase

| Direction | Port | Type |
|-----------|------|------|
| Input | `InputFile` | FASTA sequences |
| Output | `BlastDatabase` | Built database path |

## SRA Data Access

### SRAFasterqDump

| Direction | Port | Type |
|-----------|------|------|
| Input | `SRRID` | SRA accession |
| Output | `Reads` | Downloaded FASTQ |
| Output | `Reads_1` through `Reads_5` | Split reads |

### SRASAMDump

| Direction | Port | Type |
|-----------|------|------|
| Input | `SRRID` | SRA accession |
| Output | `OutputFiles` | Downloaded files |

## Utilities

### Save

| Direction | Port | Type |
|-----------|------|------|
| Input | `Var1` | Any data (port name changes if `.Variables` is set) |
| Output | `SaveFile` | Path to saved MAT file |

**Note:** If you set `saveBlock.Variables = "MyData"`, the input port name changes from `Var1` to `MyData`.

The Save block has no `Options` property. Its settings are properties: `Variables` (input port and variable names), `OutputFilename`, `FromStruct`, `Version`.

### Load

| Direction | Port | Type |
|-----------|------|------|
| Input | `MatFile` | MAT file path |
| Output | `AllVariables` | Loaded workspace |

### Concatenate

| Direction | Port | Type |
|-----------|------|------|
| Input | `Input1`, `Input2`, ... | 2 inputs by default; set `InputNames` for N inputs |
| Output | `Output` | Merged result (rename via `OutputName`) |

Properties: `InputNames`, `OutputName`, `Dimension` (concatenation dimension)

### GenomicsViewer

| Direction | Port | Type |
|-----------|------|------|
| Input | `ReferenceFile` | Reference genome |
| Input | `ReferenceIndex` | Reference index |
| Input | `Cytoband` | Cytoband file |
| Input | `Tracks` | Track data |
| Input | `TrackIndexes` | Track indices |
| Output | `GenomicsViewer` | Viewer object |

## UserFunction

Port names match the argument names you declare:

```matlab
b = bioinfo.pipeline.block.UserFunction(@myFunc, ...
    RequiredArguments=["inputData", "threshold"], ...
    OutputArguments=["result", "stats"]);
% Inputs:  inputData, threshold
% Outputs: result, stats
```

----

Copyright 2026 The MathWorks, Inc.

----

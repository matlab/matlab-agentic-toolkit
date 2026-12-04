# BLAST Result Structure Reference

## Submitting a Search

```matlab
% Read query sequence
seq = fastaread("query.fasta");

% Submit to NCBI (returns Request ID)
ridNT = blastncbi(seq.Sequence, "blastn", Database="nt", Expect=1e-10);   % default "nr" is protein
% Or a protein search with more options:
ridAA = blastncbi(seq.Sequence, "blastp", ...
    Database="swissprot", MaxNumberSequences=50);
```

**blastncbi parameters:**

| Parameter | Purpose | Default |
|-----------|---------|---------|
| `Database` | Database to search | `"nr"` |
| `Expect` | E-value threshold | `10` |
| `MaxNumberSequences` | Max hits returned | `100` |
| `Filter` | Query filter (e.g., `"L"` for low complexity) | — |
| `Word` | Word size | Program-dependent |
| `Matrix` | Substitution matrix (protein) | `"BLOSUM62"` |
| `GapCosts` | `[open extend]` penalties | Program-dependent |
| `TimeOut` | Connection timeout (seconds) | `5` |

**Programs:** `"blastn"`, `"blastp"`, `"blastx"`, `"tblastn"`, `"tblastx"`, `"megablast"`

## Retrieving Results

```matlab
% WaitTime is in MINUTES (integer); polls until ready
results = getblast(ridNT, WaitTime=5);

% Or save the results to a file and load them later
getblast(ridNT, WaitTime=5, ToFile="blast_results.xml");
saved = blastread("blast_results.xml");
```

## Result Structure Field Map

```
results (struct)
├── .RID                 — Request ID (char)
├── .Algorithm           — Program used (char)
├── .Database            — Database searched (char)
├── .QueryID             — Query identifier (char)
├── .QueryDefinition     — Query description (char)
├── .Hits (struct array) — One element per hit sequence
│   ├── .ID              — Sequence identifier, e.g. 'gi|...|ref|NT_007933.16|' (char)
│   ├── .Definition      — Full sequence description (char)
│   ├── .Accession       — Accession number (char)
│   ├── .Length           — Subject sequence length (integer)
│   └── .Hsps (struct array) — High-scoring pairs for this hit
│       ├── .Score            — Raw alignment score (integer)
│       ├── .BitScore         — Bit score (double)
│       ├── .Expect           — E-value (double)
│       ├── .Identities       — Number of identical positions (integer)
│       ├── .Positives        — Positive-scoring positions (integer)
│       ├── .Gaps             — Number of gaps (integer)
│       ├── .AlignmentLength  — Total alignment length (integer)
│       ├── .QueryIndices     — [start end] in query (1x2 vector)
│       ├── .SubjectIndices   — [start end] in subject (1x2 vector)
│       ├── .Frame            — Reading frame (translated searches)
│       └── .Alignment        — 3-by-N char array: query, match line, subject
├── .Parameters          — Search parameters (struct)
└── .Statistics          — Search statistics (struct)
```

## Critical Field Name Notes

| Wrong (common mistakes) | Correct | Notes |
|------------------------|---------|-------|
| `.Hits(i).HSPs` | `.Hits(i).Hsps` | Capital H, lowercase sps |
| `.Hits(i).Name` | `.Hits(i).Definition` (description), `.Accession` or `.ID` (identifier) | `.Name` doesn't exist in XML results |
| `.Hits(i).Hsps(j).EValue` | `.Hits(i).Hsps(j).Expect` | Matches the parameter name |
| `.Hits(i).Hsps(j).Identity` | `.Hits(i).Hsps(j).Identities` | Plural |
| `.Hits(i).Hsps(j).Length` | `.Hits(i).Hsps(j).AlignmentLength` | Full name required |

## Parsing Results

**Top hits table:**

```matlab
results = getblast(RID, WaitTime=5);
if isempty(results) || isempty(results.Hits)
    error("No BLAST hits returned.");
end
numHits = min(10, numel(results.Hits));

names = strings(numHits, 1);
evalues = zeros(numHits, 1);
pctIdentity = zeros(numHits, 1);
alignLen = zeros(numHits, 1);

for i = 1:numHits
    hit = results.Hits(i);
    hsp = hit.Hsps(1);  % Best HSP per hit
    names(i) = hit.Definition;
    evalues(i) = hsp.Expect;
    alignLen(i) = hsp.AlignmentLength;
    pctIdentity(i) = (hsp.Identities / hsp.AlignmentLength) * 100;
end

T = table((1:numHits)', names, evalues, pctIdentity, alignLen, ...
    VariableNames=["Rank", "Description", "EValue", "PctIdentity", "AlignLength"]);
disp(T);
```

**Filter by E-value:**

```matlab
% Find hits below threshold
goodHits = arrayfun(@(h) h.Hsps(1).Expect < 1e-50, results.Hits);
filteredHits = results.Hits(goodHits);
```

**Extract alignments:**

```matlab
% Get aligned sequences for first HSP of first hit
alignment = results.Hits(1).Hsps(1).Alignment;
% 3-by-N char array: alignment(1,:) = query, (2,:) = match line, (3,:) = subject
```

----

Copyright 2026 The MathWorks, Inc.

----

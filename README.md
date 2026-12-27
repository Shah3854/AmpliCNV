# AmpliCNV

Copy-number variant (CNV) calling for **BRCA1/BRCA2 amplicon sequencing** panels,
at amplicon and exon (target) level, against a baseline of normal samples.

**Free to use under the [MIT License](LICENSE)** — anyone may use, copy, modify and redistribute it.
Distributed as compiled binaries (no source).

## How it works

Each amplicon's read-pair count is turned into a fraction of the sample's total over usable amplicons,
divided by the baseline median and re-centred on the sample median (most of the panel is two-copy).
A ratio of **1.0 = 2 copies**, **~0.5 = heterozygous deletion**, **~1.5 = duplication**.

- **DEL** when ratio ≤ 0.70 and z ≤ −3; **DUP** when ratio ≥ 1.30 and z ≥ +3 (z against the baseline SD, floor 0.05).
- A target (exon) is called only if at least half of its amplicons agree; neighbouring called targets merge into one event.
- A single-amplicon event is flagged low confidence (often a primer-site SNP / allele dropout, not a true CNV).
- **MAPD** (median absolute pairwise difference of amplicon log2 ratios) measures sample noise and gates reporting.

`amplicnv-call` picks, for each sample, the baseline normals whose profile best matches it, so **one baseline
covers samples from any sequencing batch**; if no normals match the sample's batch it falls back to a
provisional, same-run correction.

## Sample / baseline requirements

- **Minimum 10 normal samples** in a baseline. Fewer is for testing only (the tool warns below 10).
- **20 normals recommended**, and **a better baseline draws its normals from several sequencing batches/runs**,
  so batch-to-batch amplicon variation is captured rather than one run's quirks.
- Normals must be **CNV-negative** and processed with the **same panel and the same 5′ read trimming** as the samples.
- Call samples against a baseline built from the **same panel**. The baseline's built-in leave-one-out check lists
  any normal that itself looks like it carries a CNV — drop those before using the baseline.

## Platform

Compiled binaries for **Linux x86_64**.

- `amplicnv-baseline` and `amplicnv-call` are **standalone** — no Python or other dependencies to
  install; `chmod +x` after download if needed.
- `amplicnv-trim` (BAM → counts) needs **pysam + samtools** at runtime. The easiest way to run it is
  the Docker image (below), which bundles them; to run it directly, install `samtools` and
  `pip install pysam==0.22.1` on a Python 3.11 host.

## Usage

```bash
# 0. (optional) Generate exact amplicon counts from a BAM — fragment-aware, primer-clipping.
#    Produces <sample>.amplicon_counts.tsv (and a trimmed BAM + stats JSON).
./amplicnv-trim -i sample.bam -b amplicons.bed -o sample
#    -> sample.amplicon_counts.tsv   (see docs/INPUT_FORMAT.md for other ways to make counts)

# 1. Build a baseline from normal samples' amplicon read-pair counts (>= 10, ideally 20 from several batches)
./amplicnv-baseline baseline --counts normals/*.amplicon_counts.tsv --bed amplicons.bed \
    --name "My BRCA baseline" --trim-front 10 -o baseline.json

# 2. Call CNVs in samples against that baseline
./amplicnv-call call --counts samples/*.amplicon_counts.tsv --bed amplicons.bed \
    --baseline baseline.json -o results/
# -> results/<sample>.cnv.json  (events, per-amplicon and per-target ratios, QC status)
```

Input `--counts` files are tab-separated with at least `amplicon` and `pairs` columns (see `example/`).
**How to generate these count files:** see [docs/INPUT_FORMAT.md](docs/INPUT_FORMAT.md).
The RefSeq exon BED in `assets/` (used for exon numbering) is found automatically when it sits beside the
binary; otherwise set `BRCA_ASSETS=/path/to/assets`.

### Example input (simulated data — no patient data)

`example/samples/` and `example/amplicons.bed` show the expected input format. Supply your own
set of **≥ 10 normal** `*.amplicon_counts.tsv` files (20 recommended, from several batches), then:

```bash
./amplicnv-baseline baseline --counts /path/to/normals/*.amplicon_counts.tsv --bed example/amplicons.bed -o baseline.json
./amplicnv-call      call     --counts example/samples/*.tsv --bed example/amplicons.bed \
                     --baseline baseline.json -o results
```

With a valid baseline, `TestDEL_Batch2` is called as a BRCA1 exon 2–3 heterozygous deletion and
`TestNormal_Batch3` has no event.

## Output plots

The parent analysis suite's web GUI renders the caller's JSON. Examples (a sample with a BRCA1 exon 2–3 deletion):

**Called events** — one row per event (raw TSV: [docs/cnv_called_events.tsv](docs/cnv_called_events.tsv)):

| type | gene | region | exons | mean_ratio | copy_number | zygosity | amplicons | size_kb | coordinates | confidence |
|---|---|---|---|---|---|---|---|---|---|---|
| DEL | BRCA1 | BRCA1 E2 – E3 | Exons 2–3 | 0.491 | 1 | heterozygous_deletion | 3/4 | 8.63 | 17:41267625-41276253 | high |

**Target (exon) level** — the deleted exons sit on the 0.5 line, in red
![Target level](docs/cnv_target_level.png)

**Amplicon level**
![Amplicon level](docs/cnv_amplicon_level.png)

## Docker

A `Dockerfile` packages the three binaries + assets (base: `python:3.11-slim`, with `samtools` and
`pysam` for `amplicnv-trim`), so you need neither Python nor a matching glibc on the host.

```bash
# build the image
docker build -t amplicnv .

# (optional) BAM -> exact amplicon counts (mount the dir holding the BAM + BED)
docker run --rm -u $(id -u):$(id -g) -v /path/to/bam_dir:/data amplicnv \
    amplicnv-trim -i sample.bam -b amplicons.bed -o sample
#   -> /path/to/bam_dir/sample.amplicon_counts.tsv

# build a baseline (mount your counts dir at /data, write output to /out)
docker run --rm -u $(id -u):$(id -g) -v /path/to/counts:/data:ro -v $PWD:/out amplicnv \
    sh -c 'amplicnv-baseline baseline --counts normals/*.tsv --bed amplicons.bed -o /out/baseline.json'

# call CNVs against that baseline
docker run --rm -u $(id -u):$(id -g) -v /path/to/counts:/data:ro -v $PWD:/out amplicnv \
    sh -c 'amplicnv-call call --counts samples/*.tsv --bed amplicons.bed --baseline /out/baseline.json -o /out/results'
```

Notes:
- The `sh -c '...'` wrapper lets the shell **inside the container** expand `*.tsv`; `-u $(id -u):$(id -g)`
  keeps output files owned by you; `/data` is the working directory in the image.
- Run a single file without the wrapper, e.g. `docker run --rm -v $PWD:/data amplicnv amplicnv-call call --counts samples/S1.amplicon_counts.tsv --bed amplicons.bed --baseline baseline.json -o results`.

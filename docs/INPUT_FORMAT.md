# Generating the amplicon count input (`*.amplicon_counts.tsv`)

AmpliCNV works on **per-amplicon read-pair counts**, not FASTQ/BAM. You give it one
`*.amplicon_counts.tsv` per sample. This page explains the format and how to make one.

## File format

Tab-separated, one row per amplicon, with a header. AmpliCNV reads only **`amplicon`** and
**`pairs`**; the other columns are informational and may be omitted.

```
amplicon      gene   target     chrom  start     end       pairs  fwd  rev
BRCA1_E2-2    BRCA1  BRCA1_E2   17     41276097  41276253  1220   808  412
BRCA1_E2-1    BRCA1  BRCA1_E2   17     41275991  41276108   868   438  430
```

| Column | Meaning | Required |
|---|---|---|
| `amplicon` | amplicon name; must match a name in the panel BED (`--bed`) | **yes** |
| `pairs` | number of read pairs assigned to that amplicon | **yes** |
| `gene`, `target`, `chrom`, `start`, `end`, `fwd`, `rev` | informational | no |

- Use the **same amplicon names** as in the panel BED you pass to AmpliCNV (`--bed`).
- Build the baseline and call samples with the **same panel and the same read trimming**.

## Where it comes from

In the full BRCA pipeline the file is produced from the aligned reads:

```
FASTQ (R1/R2)
  → align to hg19 / GRCh37 (bwa or bwa-mem2)                      → BAM
  → assign each read pair to the amplicon whose primer-free insert
    fits the fragment ends, soft-clip primers, count pairs/amplicon
  → <sample>.amplicon_counts.tsv
```

That fragment-aware, primer-clipping assignment (part of the parent suite, not this repo) is the
recommended way to generate counts, because tiled amplicons overlap and a plain region overlap
would count a read for several amplicons.

## Minimal generic recipe (approximate)

If you do not have the suite's amplicon-trim step, you can get **approximate** counts from a
coordinate-sorted BAM and the amplicon BED with `samtools` + `bedtools`. This counts, per amplicon,
the read-1 of each proper pair overlapping it — good enough to try AmpliCNV, but less precise than
fragment-aware assignment for closely tiled amplicons.

```bash
# amplicons.bed : chrom  start  end  amplicon_name   (same names as AmpliCNV's --bed)
# sample.bam    : coordinate-sorted, indexed, aligned to the same genome as the BED

samtools view -b -f 0x42 -F 0x900 sample.bam \
  | bedtools coverage -a amplicons.bed -b - -counts \
  | awk 'BEGIN{OFS="\t"; print "amplicon","chrom","start","end","pairs"}
         {print $4,$1,$2,$3,$NF}' \
  > sample.amplicon_counts.tsv
```

- `-f 0x42` keeps read-1 of properly paired reads (so each pair is counted once); `-F 0x900` drops
  secondary/supplementary alignments.
- The BAM contigs must match the BED (e.g. `17` vs `chr17`): re-name with `samtools view`/`bcftools`
  or a contig-alias BED if they differ.
- Confirm the column count matches your `bedtools` version (`$NF` is the count column).

See `example/samples/*.amplicon_counts.tsv` for ready-made example files.

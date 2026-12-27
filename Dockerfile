# AmpliCNV — BRCA amplicon CNV caller (compiled binaries)
# amplicnv-trim is an accelerated build and loads pysam from this image's
# Python, so the base carries python3.11 + pysam + samtools; the two callers
# are standalone and need none of that.
FROM python:3.11-slim
LABEL org.opencontainers.image.title="AmpliCNV" \
      org.opencontainers.image.description="BRCA1/2 amplicon CNV caller (binaries)"
RUN apt-get update \
 && apt-get install -y --no-install-recommends samtools \
 && rm -rf /var/lib/apt/lists/*
RUN pip install --no-cache-dir pysam==0.22.1
COPY amplicnv-trim amplicnv-baseline amplicnv-call /opt/amplicnv/
COPY assets /opt/amplicnv/assets
RUN chmod +x /opt/amplicnv/amplicnv-trim /opt/amplicnv/amplicnv-baseline /opt/amplicnv/amplicnv-call
ENV BRCA_ASSETS=/opt/amplicnv/assets \
    PATH=/opt/amplicnv:$PATH
WORKDIR /data

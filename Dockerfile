# AmpliCNV — BRCA amplicon CNV caller (compiled binaries)
FROM debian:trixie-slim
LABEL org.opencontainers.image.title="AmpliCNV" \
      org.opencontainers.image.description="BRCA1/2 amplicon CNV caller (binaries)"
COPY amplicnv-baseline amplicnv-call /opt/amplicnv/
COPY assets /opt/amplicnv/assets
RUN chmod +x /opt/amplicnv/amplicnv-baseline /opt/amplicnv/amplicnv-call
ENV BRCA_ASSETS=/opt/amplicnv/assets \
    PATH=/opt/amplicnv:$PATH
WORKDIR /data

# syntax=docker/dockerfile:1

ARG LXCFS_VERSION=6.0.6
ARG LXCFS_SHA256=386339ba4cde289b0f6df4fe7a614caa1e45dd91bc0200b4aff6c51bf9d5ef9e

FROM debian:bookworm-slim AS builder

ARG LXCFS_VERSION
ARG LXCFS_SHA256

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends \
      ca-certificates \
      curl \
      gcc \
      libc6-dev \
      libfuse3-dev \
      meson \
      ninja-build \
      pkg-config \
      python3 \
      python3-jinja2 \
      tar \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /src

RUN curl -fsSL "https://github.com/lxc/lxcfs/releases/download/v${LXCFS_VERSION}/lxcfs-${LXCFS_VERSION}.tar.gz" \
      -o "lxcfs-${LXCFS_VERSION}.tar.gz" \
    && echo "${LXCFS_SHA256}  lxcfs-${LXCFS_VERSION}.tar.gz" | sha256sum -c - \
    && tar -xzf "lxcfs-${LXCFS_VERSION}.tar.gz"

WORKDIR /src/lxcfs-${LXCFS_VERSION}

RUN meson setup build \
      --prefix=/usr \
      --libdir=lib \
      --buildtype=release \
      -Ddocs=false \
      -Dtests=false \
      -Dfuse-version=3 \
      '-Dinit-script=[]' \
    && ninja -C build \
    && DESTDIR=/out ninja -C build install \
    && strip /out/usr/bin/lxcfs /out/usr/lib/lxcfs/liblxcfs.so

FROM debian:bookworm-slim AS runtime

ARG LXCFS_VERSION

LABEL org.opencontainers.image.title="lxcfs" \
      org.opencontainers.image.description="Minimal LXCFS 6.x container image for Kubernetes on Talos Linux (cgroup v2)" \
      org.opencontainers.image.source="https://github.com/w1ndy/lxcfs" \
      org.opencontainers.image.version="${LXCFS_VERSION}" \
      org.opencontainers.image.licenses="LGPL-2.1-or-later"

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends \
      fuse3 \
      libfuse3-3 \
      util-linux \
    && rm -rf /var/lib/apt/lists/* \
    && mkdir -p /var/lib/lxcfs

COPY --from=builder /out/usr/bin/lxcfs /usr/bin/lxcfs
COPY --from=builder /out/usr/lib/lxcfs/liblxcfs.so /usr/lib/lxcfs/liblxcfs.so
COPY --chmod=0755 entrypoint.sh /usr/local/bin/entrypoint.sh

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]

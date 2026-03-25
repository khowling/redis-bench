FROM debian:bookworm-slim

RUN apt-get update && \
    apt-get install -y --no-install-recommends \
      ca-certificates \
      wget \
      gnupg \
      lsb-release \
      build-essential \
      autoconf \
      automake \
      libssl-dev \
      libevent-dev \
      zlib1g-dev \
      pkg-config \
      git \
      jq && \
    git clone https://github.com/Redis/memtier_benchmark.git /opt/memtier && \
    cd /opt/memtier && \
    autoreconf -ivf && \
    ./configure && \
    make -j$(nproc) && \
    make install && \
    cd / && rm -rf /opt/memtier && \
    apt-get purge -y build-essential autoconf automake git wget gnupg && \
    apt-get autoremove -y && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/*

COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

ENTRYPOINT ["/entrypoint.sh"]

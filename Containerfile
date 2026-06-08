FROM debian:trixie-slim AS base

ENV DEBIAN_FRONTEND noninteractive

RUN set -eux; \
    apt-get update; \
    apt-get install -y --no-install-recommends procps libssl3t64 zlib1g libpcre2-posix3 libpcre2-8-0 libpcre2-16-0 libpcre2-32-0 liblua5.4-0 libatomic1 socat libjemalloc2; \
    apt-get clean; \
    rm -rf /var/lib/apt/lists/*

FROM base AS builder

ENV HAPROXY_BRANCH 3.4
ENV HAPROXY_MINOR 3.4.0
ENV HAPROXY_SHA256 9298f565c2a9ba8a4e7f89c54be2c5d3fd960b5b304eb5515e15d29d2c15d4f7
ENV HAPROXY_SRC_URL http://www.haproxy.org/download

ENV DEBIAN_FRONTEND noninteractive

RUN set -eux; \
    apt-get update; \
    apt-get install -y --no-install-recommends gcc make libc6-dev libssl-dev libpcre2-dev zlib1g-dev liblua5.4-dev libjemalloc-dev curl tar ca-certificates; \
    curl -sfSL "${HAPROXY_SRC_URL}/${HAPROXY_BRANCH}/src/haproxy-${HAPROXY_MINOR}.tar.gz" -o haproxy.tar.gz; \
    echo "${HAPROXY_SHA256} *haproxy.tar.gz" | sha256sum -c -; \
    mkdir -p /tmp/haproxy; \
    tar -xzf haproxy.tar.gz -C /tmp/haproxy --strip-components=1; \
    rm -f haproxy.tar.gz; \
    make -C /tmp/haproxy -j"$(nproc)" TARGET=linux-glibc CPU=generic USE_PCRE2=1 USE_PRCR2_JIT=1 \
                            USE_TFO=1 USE_LINUX_TPROXY=1 USE_LUA=1 USE_GETADDRINFO=1 \
                            USE_PROMEX=1 USE_SLZ=1 USE_PTHREAD_EMULATION=1 \
                            USE_OPENSSL=1 USE_QUIC=1 \
                            ADDLIB=-ljemalloc \
                            all; \
    make -C /tmp/haproxy TARGET=linux-glibc install-bin

FROM base

MAINTAINER Jason Galens <jason@galensfamily.org>

LABEL Name HAProxy
LABEL Version 3.4.0

ENV HAPROXY_UID haproxy
ENV HAPROXY_GID haproxy

ENV DEBIAN_FRONTEND noninteractive

COPY --from=builder /usr/local/sbin/haproxy /usr/local/sbin/haproxy
COPY --from=builder /tmp/haproxy/examples/errorfiles/ /etc/haproxy/errors

RUN set -eux; \
    groupadd "${HAPROXY_GID}"; \
    useradd -g "${HAPROXY_GID}" "${HAPROXY_UID}"; \
    chmod +x /usr/local/sbin/haproxy; \
    ln -s /usr/local/sbin/haproxy /usr/sbin/haproxy; \
    mkdir -p /var/lib/haproxy; \
    chown "${HAPROXY_UID}:${HAPROXY_GID}" /var/lib/haproxy; \
    mkdir -p /etc/haproxy

COPY haproxy.cfg /etc/haproxy
COPY entrypoint.sh /

STOPSIGNAL SIGUSR1

ENTRYPOINT ["/entrypoint.sh"]
CMD ["haproxy", "-f", "/etc/haproxy/haproxy.cfg"]

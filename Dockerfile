# check=skip=InvalidDefaultArgInFrom

# BASE_IMAGE is required and comes from .base-image/Dockerfile.
ARG BASE_IMAGE
FROM ${BASE_IMAGE} AS base

# Install runtime dependencies
RUN apt-get update && apt-get upgrade -y && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    libedit2 \
    libjansson4 \
    libsqlite3-0 \
    libssl3 \
    libxml2 \
    msmtp \
    msmtp-mta \
    uuid-runtime \
    && rm -rf /var/lib/apt/lists/*

FROM base AS build

# Asterisk version (passed from build-args, see VERSION file)
ARG ASTERISK_VERSION

# Sound file format (wav, gsm, ulaw, alaw, g722, sln16)
ARG SOUND_FORMAT=wav

# Install build dependencies
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    ccache \
    dnsutils \
    libedit-dev \
    libsqlite3-dev \
    libssl-dev \
    libxml2-dev \
    net-tools \
    pkg-config \
    sqlite3 \
    uuid-dev \
    && rm -rf /var/lib/apt/lists/*

# Setup ccache
ENV PATH="/usr/lib/ccache:${PATH}"
ENV CCACHE_DIR="/root/.ccache"

# Download Asterisk
WORKDIR /tmp
RUN curl -fsSL https://downloads.asterisk.org/pub/telephony/asterisk/releases/asterisk-${ASTERISK_VERSION}.tar.gz \
    -o asterisk.tar.gz

# Extract Asterisk
RUN tar -xzf asterisk.tar.gz

# Configure Asterisk
WORKDIR /tmp/asterisk-${ASTERISK_VERSION}
RUN ./configure --with-jansson-bundled

# Disable BUILD_NATIVE to avoid illegal instructions on different CPUs
RUN make menuselect.makeopts && \
    menuselect/menuselect --disable BUILD_NATIVE menuselect.makeopts

# Build Asterisk
RUN make -j$(nproc)

# Install Asterisk
RUN make install && make samples

# Cleanup
WORKDIR /
RUN rm -rf /tmp/asterisk-${ASTERISK_VERSION} /tmp/asterisk.tar.gz

# Collect the old database converter only in releases that still install it.
RUN mkdir /tmp/asterisk-sbin && \
    cp -p /usr/sbin/asterisk /usr/sbin/safe_asterisk /tmp/asterisk-sbin/ && \
    if [ -f /usr/sbin/astdb2sqlite3 ]; then cp -p /usr/sbin/astdb2sqlite3 /tmp/asterisk-sbin/; fi

# Archive libraries for final stage
RUN tar -czf /tmp/asterisk-libs.tar.gz \
    /usr/lib/libasterisk* \
    /usr/lib/*/libasterisk* 2>/dev/null || tar -czf /tmp/asterisk-libs.tar.gz /usr/lib/libasterisk* 2>/dev/null || true

FROM base AS final

# Sound file format argument for final stage
ARG SOUND_FORMAT=wav

# Copy compiled Asterisk from build stage
COPY --from=build /usr/lib/asterisk /usr/lib/asterisk
COPY --from=build /tmp/asterisk-sbin/ /usr/sbin/
COPY --from=build /var/lib/asterisk /var/lib/asterisk
COPY --from=build /var/spool/asterisk /var/spool/asterisk
COPY --from=build /var/log/asterisk /var/log/asterisk
COPY --from=build /var/run/asterisk /var/run/asterisk
COPY --from=build /etc/asterisk /etc/asterisk
COPY --from=build /tmp/asterisk-libs.tar.gz /tmp/asterisk-libs.tar.gz

# Extract libraries
RUN tar -xzf /tmp/asterisk-libs.tar.gz -C / && rm /tmp/asterisk-libs.tar.gz

# Create asterisk user and group
RUN groupadd -r asterisk && \
    useradd -r -g asterisk -d /var/lib/asterisk -s /bin/false asterisk && \
    chown -R asterisk:asterisk /var/lib/asterisk /var/spool/asterisk /var/log/asterisk /var/run/asterisk /etc/asterisk

# Download and install Japanese sound files
RUN mkdir -p /var/lib/asterisk/sounds/ja
RUN curl -fsSL https://downloads.asterisk.org/pub/telephony/sounds/asterisk-core-sounds-ja-${SOUND_FORMAT}-current.tar.gz \
    | tar -xz -C /var/lib/asterisk/sounds/ja
RUN chown -R asterisk:asterisk /var/lib/asterisk/sounds/ja
RUN mkdir -p /usr/share/asterisk/sounds && \
    ln -s /var/lib/asterisk/sounds/ja /usr/share/asterisk/sounds/ja

# Note: Configuration is done via environment variables at runtime.
# Default configuration files are included from the Asterisk package.
# Users should extract, customize, and mount their own configuration files at runtime.
# Mount custom configs: -v ./sip.conf:/etc/asterisk/sip.conf:ro

# Expose SIP and RTP ports
EXPOSE 5060/udp 10000-10100/udp

# Add entrypoint script
COPY entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

# Add healthcheck script
COPY healthcheck.sh /usr/local/bin/healthcheck.sh
RUN chmod +x /usr/local/bin/healthcheck.sh

HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD ["/usr/local/bin/healthcheck.sh"]

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]

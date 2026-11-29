FROM python:3.12-slim

ARG TARGETARCH
ARG XRAY_VERSION=latest

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        bash \
        ca-certificates \
        curl \
        iproute2 \
        openssh-client \
        procps \
        unzip \
    && rm -rf /var/lib/apt/lists/* \
    && case "$TARGETARCH" in \
        amd64) XRAY_ASSET="Xray-linux-64.zip" ;; \
        arm64) XRAY_ASSET="Xray-linux-arm64-v8a.zip" ;; \
        *) echo "Unsupported build architecture: $TARGETARCH" >&2; exit 1 ;; \
    esac \
    && if [ "$XRAY_VERSION" = "latest" ]; then \
        XRAY_URL="https://github.com/XTLS/Xray-core/releases/latest/download/$XRAY_ASSET"; \
    else \
        XRAY_URL="https://github.com/XTLS/Xray-core/releases/download/$XRAY_VERSION/$XRAY_ASSET"; \
    fi \
    && curl -fsSL "$XRAY_URL" -o /tmp/xray.zip \
    && unzip -p /tmp/xray.zip xray > /usr/local/bin/xray \
    && chmod 0755 /usr/local/bin/xray \
    && rm -f /tmp/xray.zip \
    && python -m pip install --no-cache-dir pywebpush fido2 \
    && useradd --system --uid 10001 --create-home owrt \
    && install -d -o owrt -g owrt /var/lib/owrt-remote /opt/owrt-remote

COPY --chown=10001:10001 vps/owrt-remote-hub.py vps/mobile_api.py /opt/owrt-remote/
COPY --chown=10001:10001 vps/static/ /opt/owrt-remote/static/
COPY docker/entrypoint.sh /usr/local/bin/owrt-entrypoint
COPY docker/xray-control.sh /usr/local/bin/owrt-xray-control

RUN chmod 0755 /usr/local/bin/owrt-entrypoint /usr/local/bin/owrt-xray-control

ENV OWRT_REMOTE_BIND=0.0.0.0 \
    OWRT_REMOTE_PORT=8088 \
    OWRT_REMOTE_STATE_DIR=/var/lib/owrt-remote \
    OWRT_REMOTE_XRAY_CONFIG=/var/lib/owrt-remote/owrt-remote.json \
    OWRT_REMOTE_XRAY_BIN=/usr/local/bin/xray \
    OWRT_REMOTE_XRAY_RESTART_COMMAND="/usr/local/bin/owrt-xray-control restart"

WORKDIR /opt/owrt-remote
USER 10001:10001

EXPOSE 8088/tcp 8443/tcp
VOLUME ["/var/lib/owrt-remote"]

ENTRYPOINT ["/usr/local/bin/owrt-entrypoint"]

ARG CLOUD_SDK_VERSION=572.0.0
ARG CLOUD_SDK_IMAGE_DIGEST=sha256:8df5f012980b7acd9ae2207876568da2b4d84b7c99e3fb5cbaf892648a5471a0
FROM gcr.io/google.com/cloudsdktool/google-cloud-cli:${CLOUD_SDK_VERSION}-stable@${CLOUD_SDK_IMAGE_DIGEST} AS emulator

ARG CLOUD_SDK_VERSION
ARG DEBIAN_FRONTEND=noninteractive
SHELL ["/bin/bash", "-o", "pipefail", "-c"]
WORKDIR /tmp

RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
        gnupg \
        lsb-release && \
    CLOUD_SDK_REPO="cloud-sdk-$(lsb_release -c -s)" && \
    curl -fsSL https://packages.cloud.google.com/apt/doc/apt-key.gpg \
        | gpg --dearmor -o /etc/apt/keyrings/google-cloud-cli.gpg && \
    echo "deb [signed-by=/etc/apt/keyrings/google-cloud-cli.gpg] https://packages.cloud.google.com/apt ${CLOUD_SDK_REPO} main" \
        > /etc/apt/sources.list.d/google-cloud-sdk.list && \
    apt-get update && \
    apt-get download google-cloud-cli-firestore-emulator=${CLOUD_SDK_VERSION}-0 && \
    dpkg-deb --extract \
        "google-cloud-cli-firestore-emulator_${CLOUD_SDK_VERSION}-0_all.deb" \
        /opt/firestore-emulator-root && \
    rm "google-cloud-cli-firestore-emulator_${CLOUD_SDK_VERSION}-0_all.deb" && \
    rm -rf /var/lib/apt/lists/*

FROM gcr.io/google.com/cloudsdktool/google-cloud-cli:${CLOUD_SDK_VERSION}-stable@${CLOUD_SDK_IMAGE_DIGEST}

ARG DEBIAN_FRONTEND=noninteractive

RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        netcat-openbsd \
        openjdk-21-jre-headless \
        tini && \
    rm -rf /var/lib/apt/lists/*

COPY --from=emulator /opt/firestore-emulator-root/ /
COPY docker-entrypoint.sh healthcheck.sh /usr/local/bin/

ENV FIRESTORE_EMULATOR_HOST_PORT=0.0.0.0:8080 \
    FIRESTORE_EMULATOR_DATABASE_MODE=firestore-native

EXPOSE 8080

HEALTHCHECK --interval=2s --timeout=2s --start-period=20s --retries=15 \
    CMD ["/usr/local/bin/healthcheck.sh"]

USER cloudsdk

ENTRYPOINT ["/usr/bin/tini", "-g", "--", "/usr/local/bin/docker-entrypoint.sh"]

LABEL org.opencontainers.image.title="Firestore Emulator Service Container" \
      org.opencontainers.image.description="Google Cloud Firestore emulator optimized for GitHub Actions service containers" \
      org.opencontainers.image.source="https://github.com/karupanerura/google-cloud-firestore-emulator-service-container" \
      org.opencontainers.image.licenses="MIT"

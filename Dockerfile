ARG baseIMAGE=mariadb \
    baseTAG=latest

FROM ${baseIMAGE}:${baseTAG} AS builder

ARG baseIMAGE

RUN --mount=type=bind,source=root/install.sh,target=/tmp/install.sh \
    if [ "${baseIMAGE}" = 'alpine' ]; then \
      echo "**** install bash ****"; \
      apk add --no-cache --upgrade bash; \
    fi && \
    /bin/bash /tmp/install.sh build-deps

ARG EPGD_DEV="false" \
    epgdVersion="unknown" \
    epgdRevision=""

RUN --mount=type=bind,source=root/install.sh,target=/tmp/install.sh \
    --mount=type=bind,source=root/tmp/epglv_utf8.patch,target=/tmp/epglv_utf8.patch \
    /bin/bash /tmp/install.sh build


FROM ${baseIMAGE}:${baseTAG} AS runtime

ARG baseIMAGE \
    mariadbVersion="unknown"

ENV LANG="en_US.UTF-8"

RUN --mount=type=bind,source=root/install.sh,target=/tmp/install.sh \
    if [ "${baseIMAGE}" = 'alpine' ]; then \
      echo "**** install bash ****"; \
      apk add --no-cache --upgrade bash; \
    fi && \
    /bin/bash /tmp/install.sh runtime

COPY --from=builder /out-epglv/ /

COPY --chmod=755 root/usr/local/bin/mariadb-epglv.sh /usr/local/bin/mariadb-epglv.sh
COPY --chmod=644 root/docker-entrypoint-initdb.d/mysql-first-time.sql /docker-entrypoint-initdb.d/mysql-first-time.sql

ARG authors="A. Hemmerle <github.com/lapicidae>" \
    baseDIGEST \
    baseTAG \
    dateTime \
    epgdRevision \
    epgdVersion \
    imageRevision

LABEL org.opencontainers.image.authors="${authors}" \
      org.opencontainers.image.base.digest="${baseDIGEST}" \
      org.opencontainers.image.base.name="docker.io/library/${baseIMAGE}:${baseTAG}" \
      org.opencontainers.image.created="${dateTime}" \
      org.opencontainers.image.description="Slightly modified MariaDB with EPG2VDR Levenshtein distance support" \
      org.opencontainers.image.documentation="https://github.com/lapicidae/mariadb-epglv/blob/master/README.md" \
      org.opencontainers.image.licenses="GPL-2.0-only AND GPL-3.0-only AND GPL-3.0-or-later" \
      org.opencontainers.image.revision="${imageRevision}" \
      org.opencontainers.image.source="https://github.com/lapicidae/mariadb-epglv" \
      org.opencontainers.image.title="mariadb-epglv" \
      org.opencontainers.image.url="https://github.com/lapicidae/mariadb-epglv" \
      org.opencontainers.image.vendor="lapicidae" \
      org.opencontainers.image.version="${mariadbVersion}" \
      io.github.lapicidae.epglv.revision="${epgdRevision}" \
      io.github.lapicidae.epglv.version="${epgdVersion}"

VOLUME /var/lib/mysql

EXPOSE 3306

ENTRYPOINT ["/mariadb-epglv.sh", "mariadbd"]

[![epglv](epglv-logo.svg)](https://github.com/lapicidae/mariadb-epglv)

Slightly modified [MariaDB (latest)](https://hub.docker.com/_/mariadb?tab=tags) docker image with EPG2VDR Levenshtein distance support.

# [lapicidae/mariadb-epglv](https://github.com/lapicidae/mariadb-epglv)

[![GitHub Repo stars](https://img.shields.io/github/stars/lapicidae/mariadb-epglv?color=3c0e7b&logo=github&logoColor=fff&style=for-the-badge)](https://github.com/lapicidae/mariadb-epglv)
[![Docker Pulls](https://img.shields.io/docker/pulls/lapicidae/mariadb-epglv?color=3c0e7b&label=pulls&logo=docker&logoColor=fff&style=for-the-badge)](https://hub.docker.com/r/lapicidae/mariadb-epglv)
[![Docker Stars](https://img.shields.io/docker/stars/lapicidae/mariadb-epglv?color=3c0e7b&label=stars&logo=docker&logoColor=fff&style=for-the-badge)](https://hub.docker.com/r/lapicidae/mariadb-epglv)
[![GitHub Workflow Status](https://img.shields.io/github/actions/workflow/status/lapicidae/mariadb-epglv/docker.yml?logo=github&logoColor=ffffff&style=for-the-badge)](https://github.com/lapicidae/mariadb-epglv/actions/workflows/docker.yml)

## Features

- regular and timely application updates
- integrated [epglv](https://github.com/horchi/vdr-epg-daemon/tree/master/epglv)
- recommended settings (deactivatable)
- creates [epgd database](root/docker-entrypoint-initdb.d/mysql-first-time.sql) automatically on first run

### _Note_

The images are automatically rebuilt when any of the following sources receive an update:

- [MariaDB](https://hub.docker.com/_/mariadb) Official Docker Image - latest & lts
- [Alpine Linux](https://hub.docker.com/_/alpine) Official Docker Image - latest
- [vdr-epg-daemon](https://github.com/horchi/vdr-epg-daemon) GitHub repository

## Image Tags

Images are published to [GitHub Container Registry](https://ghcr.io/lapicidae/mariadb-epglv) (`ghcr.io/lapicidae/mariadb-epglv`) and [Docker Hub](https://hub.docker.com/r/lapicidae/mariadb-epglv) (`lapicidae/mariadb-epglv`).

| Tag                                          | Description                                                                                                                                                                                             |
| -------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `latest`                                     | Latest stable release based on the official [MariaDB](https://hub.docker.com/_/mariadb/tags?name=latest) image (always points to the highest MariaDB version)                                           |
| `mariadb`                                    | Latest stable release based on the official [MariaDB](https://hub.docker.com/_/mariadb/tags?name=latest) image with the latest `epglv` release tag                                                      |
| `lts`                                        | Long-Term Support release based on the official [MariaDB (`lts`)](https://hub.docker.com/_/mariadb/tags?name=lts) image                                                                                 |
| `12`, `12.3`, `12.3.4`                       | Version-pinned MariaDB-based images following the MariaDB version (`<major>`, `<major>.<minor>`, `<major>.<minor>.<patch>`)                                                                             |
| `alpine`                                     | Stable release based on [Alpine Linux](https://hub.docker.com/_/alpine/tags?name=latest) _(usually contains an older [MariaDB version](https://pkgs.alpinelinux.org/package/edge/main/x86_64/mariadb))_ |
| `alpine-11`, `alpine-11.8`, `alpine-11.8.10` | Version-pinned Alpine images following the packaged Alpine MariaDB version                                                                                                                              |
| `dev`                                        | Development build with `epglv` from the `vdr-epg-daemon` `master` branch (MariaDB base)                                                                                                                 |

## Getting Started

> :warning: **WARNING: If you migrate data from another MariaDB, please make a backup!**  
> We are not liable if data is lost or databases stop working.

**Please read the official [instructions](https://hub.docker.com/_/mariadb)!**

### Extra Parameters

All parameters below are optional environment variables passed via `docker run -e KEY=VALUE` or `environment:` in [docker-compose.yml](docker-compose.yml).

#### EPGlv specific variables:

| Parameter        | Default     | Function                                                                                                                                    |
| ---------------- | ----------- | ------------------------------------------------------------------------------------------------------------------------------------------- |
| `LANG`           | en_US.UTF-8 | Locale for MariaDB (see [list](https://sourceware.org/git/?p=glibc.git;a=blob_plain;f=localedata/SUPPORTED;hb=HEAD); **ignored on Alpine**) |
| `TZ`             | UTC         | Timezone (e.g. `Europe/London`)                                                                                                             |
| `EPGD_RECOMMEND` | true        | Apply recommended MariaDB settings (`false` to disable)                                                                                     |

#### Fine-tuning the recommended settings:

Can only be used if `EPGD_RECOMMEND=false` has **not** been set.

| Parameter                         | Default / Recommended Value                                         | Function                                                                                                |
| --------------------------------- | ------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------- |
| `RCMD_INNODB_BUFFER_POOL_SIZE`    | Calculated automatically (50% of the allocated resp. available RAM) | [MariaDB Knowledge Base](https://mariadb.com/kb/en/innodb-system-variables/#innodb_buffer_pool_size)    |
| `RCMD_INNODB_LOCK_WAIT_TIMEOUT`   | 300                                                                 | [MariaDB Knowledge Base](https://mariadb.com/kb/en/innodb-system-variables/#innodb_lock_wait_timeout)   |
| `RCMD_INNODB_ROLLBACK_ON_TIMEOUT` | 1                                                                   | [MariaDB Knowledge Base](https://mariadb.com/kb/en/innodb-system-variables/#innodb_rollback_on_timeout) |
| `RCMD_INNODB_SNAPSHOT_ISOLATION`  | 0                                                                   | [MariaDB Knowledge Base](https://mariadb.com/kb/en/innodb-system-variables/#innodb_snapshot_isolation)  |
| `RCMD_INNODB_USE_NATIVE_AIO`      | 0                                                                   | [MariaDB Knowledge Base](https://mariadb.com/kb/en/innodb-system-variables/#innodb_use_native_aio)      |
| `RCMD_TABLE_DEFINITION_CACHE`     | 856                                                                 | [MariaDB Knowledge Base](https://mariadb.com/kb/en/server-system-variables/#table_definition_cache)     |
| `RCMD_TRANSACTION_ISOLATION`      | READ-COMMITTED                                                      | [MariaDB Knowledge Base](https://mariadb.com/kb/en/server-system-variables/#tx_isolation)               |

#### Maintenance mode (**CAUTION!** Use only if you know what you are doing):

| Parameter                     | Default | Function                                                                  |
| ----------------------------- | ------- | ------------------------------------------------------------------------- |
| `MAINT_INNODB_FORCE_RECOVERY` | 0       | [InnoDB Recovery Modes](https://mariadb.com/kb/en/innodb-recovery-modes/) |

## Thanks

- **[VDR EPG Daemon Team](https://github.com/horchi/vdr-epg-daemon)**
- **[MariaDB](https://mariadb.com/)**

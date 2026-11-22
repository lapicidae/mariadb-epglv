#!/bin/bash

## exit when any command fails
set -eE

## Ideally, change these variables via 'docker build-arg'
# e.g.: docker build --tag mariadb-epglv --build-arg EPGD_DEV=true .
inVM=${inVM:-"false"}
EPGD_DEV=${EPGD_DEV:-"false"}
epgdREPO=${epgdREPO:-"https://github.com/horchi/vdr-epg-daemon.git"}
epgdVersion=${epgdVersion:-"unknown"}
baseIMAGE=${baseIMAGE:-"alpine"}
baseTAG=${baseTAG:-"latest"}
mariadbVersion=${mariadbVersion:-"unknown"}
LANG=${LANG:-"en_US.UTF-8"}

## Do not change!
export LC_ALL="C"

## colored notifications
_ntfy() {
	printf '\e[36;1;2m**** %-6s ****\e[m\n' "$@"
}

## error messages before exiting
trap 'printf "\n\e[35;1;2m%s\e[m\n" "KILLED!"; exit 130' INT
trap 'printf "\n\e[31;1;2m> %s\nCommand terminated with exit code %s.\e[m\n" "$BASH_COMMAND" "$?"' ERR

if [ "$baseIMAGE" = 'alpine' ]; then
	buildPKG=(
		gcc
		git
		make
		mariadb-dev
		musl-dev
		patch
	)
	installPKG=(apk add --no-cache --upgrade)
	removePKG=(apk del --no-cache)
	mariadbPLGDIR='/usr/lib/mariadb/plugin'
elif [ "$baseIMAGE" = 'mariadb' ]; then
	buildPKG=(
		build-essential
		git
		libmariadb-dev
	)
	export DEBIAN_FRONTEND="noninteractive"
	installPKG=(apt-get install -qy --no-install-recommends)
	removePKG=(apt-get purge -qy --auto-remove)
	serverBin="$(command -v mariadbd || command -v mysqld || true)"
	mariadbPLGDIR=''
	if [ -n "$serverBin" ]; then
		while read -r key val _; do
			if [ "$key" = 'plugin-dir' ] && [[ "$val" == /* ]]; then
				mariadbPLGDIR="${val%/}"
				break
			fi
		done < <("$serverBin" --verbose --help 2>/dev/null)
	fi
	mariadbPLGDIR="${mariadbPLGDIR:-/usr/lib/mysql/plugin}"
else
	printf '\e[31;1;2m!!! WRONG BASE IMAGE !!!\e[m\n'
	exit 1
fi

_apt_update() {
	if [ "$baseIMAGE" = 'mariadb' ]; then
		if ! stat -c "%a" '/tmp' | grep -q '1777'; then	# Workaround for apt GPG error
			chmod 1777 /tmp
		fi
		apt-get update -qq
	fi
}

phase_build_deps() {
	_ntfy 'install build packages'
	_apt_update
	"${installPKG[@]}" "${buildPKG[@]}"
}

phase_build() {
	local target='mysqlepglv.so'
	local commitTs

	if [ "$EPGD_DEV" != 'true' ] && { [ -z "$epgdVersion" ] || [ "$epgdVersion" = 'unknown' ]; }; then
		epgdVersion="$(git ls-remote --tags --sort=-version:refname --refs "$epgdREPO" | head -n 1 | cut -d/ -f3)"
	fi

	_ntfy "compile & install ${epgdVersion}"
	rm -rf /tmp/vdr-epg-daemon
	if [ "$EPGD_DEV" = 'true' ] || [ -z "$epgdVersion" ] || [ "$epgdVersion" = 'unknown' ]; then
		git clone --depth 1 "$epgdREPO" /tmp/vdr-epg-daemon
	else
		git -c advice.detachedHead=false clone --depth 1 --single-branch --branch "$epgdVersion" "$epgdREPO" /tmp/vdr-epg-daemon || \
			git clone --depth 1 "$epgdREPO" /tmp/vdr-epg-daemon
	fi
	cd /tmp/vdr-epg-daemon/epglv || exit 1

	if [ "$baseIMAGE" = 'alpine' ]; then
		patch -p1 -i /tmp/epglv_utf8.patch -d /tmp/vdr-epg-daemon
		make -f Makefile.alpine
		target='epglv.so'
	else
		make all
	fi

	strip --strip-unneeded "${target}"
	install -D -m 644 "${target}" "/out-epglv${mariadbPLGDIR}/mysqlepglv.so"

	commitTs="$(TZ=UTC git log -1 --format=%cd --date=format-local:'%Y%m%d%H%M.%S')"
	TZ=UTC find /out-epglv -exec touch -t "${commitTs}" {} +

	cd /tmp || exit 1
	rm -rf /tmp/vdr-epg-daemon
}

phase_runtime() {
	_ntfy 'prepare'
	local runtimePKG=()
	if [ "$baseIMAGE" = 'alpine' ]; then
		runtimePKG=(
			coreutils
			findutils
			mariadb
			mariadb-client
			mariadb-server-utils
			pwgen
			socat
			tzdata
			zstd
		)
	else
		runtimePKG=(
			locales
		)
		_apt_update
	fi

	_ntfy 'install runtime packages'
	"${installPKG[@]}" "${runtimePKG[@]}"

	if [ "$baseIMAGE" = 'alpine' ]; then
		_ntfy 'install gosu'
		if ! grep -q '^@testing ' /etc/apk/repositories; then
			echo '@testing https://dl-cdn.alpinelinux.org/alpine/edge/testing' >> '/etc/apk/repositories'
		fi
		"${installPKG[@]}" gosu@testing

		_ntfy 'folders and symlinks'
		rm -rf /var/lib/mysql
		mkdir -p /var/lib/mysql /run/mysqld
		ln -sf /usr/local/bin/mariadb-epglv.sh /mariadb-epglv.sh

		_ntfy 'change permissions'
		chown -R mysql:mysql /var/lib/mysql /run/mysqld
		chmod 1777 /run/mysqld
		if [ -f /usr/local/bin/mariadb-epglv.sh ]; then
			chmod 755 /usr/local/bin/mariadb-epglv.sh
		fi

		_ntfy 'workarounds'
		# comment out a few problematic configuration values
		find /etc/my* -name '*.cnf' -print0 \
			| xargs -0 grep -lE '^(bind-address|log|user\s)' \
			| xargs -0 -I {} bash -c 'sed -Ei "s/^(bind-address|log|user\s)/#&/" "{}"'
		# don't reverse lookup hostnames, they are usually another container
		printf '[mariadb]\nhost-cache-size=0\nskip-name-resolve\n' > /etc/my.cnf.d/05-skipcache.cnf

		_ntfy 'configuration'
		sed -i '/^skip-networking/ s/./#&/' /etc/my.cnf.d/mariadb-server.cnf

		printf '%s\n%s\n%s\n%s\n%s\n\n' \
			'# this is only for the mariadbd daemon' \
			'[mariadbd]' \
			'pid-file=/run/mysqld/mysqld.pid' \
			'basedir=/usr' \
			'expire_logs_days=10 ' \
		>> '/etc/my.cnf.d/mariadb-server.cnf'

		_ntfy 'entrypoint & healthcheck'
		wget -O /usr/local/bin/docker-entrypoint.sh https://github.com/MariaDB/mariadb-docker/raw/refs/heads/master/docker-entrypoint.sh
		chmod 755 /usr/local/bin/docker-entrypoint.sh
		sed -i "s/%%MARIADB_VERSION_BASIC%%/${mariadbVersion}/g" /usr/local/bin/docker-entrypoint.sh
		wget -O /usr/local/bin/healthcheck.sh https://github.com/MariaDB/mariadb-docker/raw/refs/heads/master/healthcheck.sh
		chmod 755 /usr/local/bin/healthcheck.sh
	else
		_ntfy 'locale'
		local lang_name="${LANG%%.*}"
		local lang_language="${LANG%%_*}"
		local -a req_locales=('de_DE.UTF-8')
		if [ "$LANG" != 'de_DE.UTF-8' ]; then
			req_locales+=("$LANG")
		fi
		locale-gen "${req_locales[@]}"
		update-locale LANG="${LANG}" LANGUAGE="${lang_name}:${lang_language}"

		_ntfy 'folders and symlinks'
		ln -sf /usr/local/bin/mariadb-epglv.sh /mariadb-epglv.sh

		_ntfy 'change permissions'
		if [ -f /usr/local/bin/mariadb-epglv.sh ]; then
			chmod 755 /usr/local/bin/mariadb-epglv.sh
		fi
	fi

	_ntfy 'cleanup'
	if [ "$baseIMAGE" = 'alpine' ]; then
		rm -rf /var/tmp/* /var/cache/apk/*
	else
		apt-get clean
		rm -rf /var/lib/apt/lists/* /usr/share/doc/* /usr/share/man/* /var/tmp/*
	fi
	find /tmp -mindepth 1 -maxdepth 1 ! -name 'install.sh' ! -name 'epglv_utf8.patch' -exec rm -rf {} +
}

phase_all() {
	phase_runtime
	phase_build_deps
	phase_build
	cp -a /out-epglv/. /

	if [ -f /usr/local/bin/mariadb-epglv.sh ]; then
		chmod 755 /usr/local/bin/mariadb-epglv.sh
	fi

	_ntfy 'cleanup'
	"${removePKG[@]}" "${buildPKG[@]}"
	if [ "$baseIMAGE" = 'alpine' ]; then
		rm -rf /out-epglv /var/tmp/* /var/cache/apk/*
	else
		apt-get clean
		rm -rf /out-epglv /var/lib/apt/lists/* /usr/share/doc/* /usr/share/man/* /var/tmp/*
	fi
	find /tmp -mindepth 1 -maxdepth 1 ! -name 'install.sh' -exec rm -rf {} +

	if [ "$0" = '/install.sh' ] && { [ -f '/.dockerenv' ] || [ "$inVM" = 'true' ]; }; then
		_ntfy "delete this installer ($0)"
		rm -f -- "$0"
	fi
}

_usage() {
	cat <<EOF
Usage: $0 [phase]

Phases:
  all (default)     Run all phases for single-stage / VM install
  build-deps        Install build packages
  build             Compile and strip epglv plugin
  runtime           Install runtime packages, locale/config and symlinks
  -h, --help, help  Show this help
EOF
}

case "${1:-}" in
	""|all)         phase_all ;;
	build-deps)     phase_build_deps ;;
	build)          phase_build ;;
	runtime)        phase_runtime ;;
	-h|--help|help) _usage; exit 0 ;;
	*)              _usage >&2; exit 1 ;;
esac

_ntfy "all done (${1:-all})"

# ptbdynamic tenant-repo template v2.0.1 (ptbdynamic/platform, templates/tenant-repo/Dockerfile).
# Copy it to the tenant repo's root unchanged where you can; when you change
# it, keep the contract below, which the platform's app chart relies on.
#
# Contract (gitops/charts/app):
#   - linux/arm64, built by .github/workflows/build.yml
#   - serves HTTP on port 8080, answers GET /up when healthy (Laravel's default)
#   - runs as user 33 (www-data) with no capabilities, no privilege escalation
#   - "php artisan migrate --force" works with the same image and environment
#   - configuration and secrets come from the environment at run time (DB_*,
#     APP_KEY and the rest), never baked in
#
# Base images are pinned by digest. Bump the tag and the digest together.
#
# Debian's security fixes are applied at build time (apt-get upgrade in the
# php stage), because the build's scan fails on any fixable critical or high
# CVE and the pinned base image goes stale between its own releases: on 8 Dec
# 2026 Debian's fixes made 128 of them fixable in the 3 Dec image, and no
# newer one existed (docs/gotchas/containers/base-image-cves-between-releases.md).
# The trade-off: the image is no longer reproducible from the base digest
# alone; two builds a day apart can contain different Debian packages. The
# base digest still fixes everything else, the build log lists what was
# upgraded, and the SBOM attached to each image records what it contains.
# Headers and compilers (-dev packages) are needed only to build the PHP
# extensions, so they are purged after, which also removes their CVEs
# (linux-libc-dev alone carries most of them); a check then fails the build
# if an extension no longer loads.

ARG FRANKENPHP_IMAGE=dunglas/frankenphp:1.14.1-php8.4.28-trixie@sha256:0cc79768c49b8e9a7696cdc7acce50357bb9f8b97bf75bdeedebf9b740b2a39a
ARG COMPOSER_IMAGE=composer:2.11.3@sha256:5b2137f112f939a92788ceb5e55f54859d9dbf467a44037cf7760bdda949f365
ARG NODE_IMAGE=node:24.23.0-trixie-slim@sha256:83079001d4ca6bf276035aa1c7b819b9542fc87a858a4fdc52ccc014bbf92143

FROM ${COMPOSER_IMAGE} AS composer

# PHP with the extensions the app needs. Same base for building and running,
# so Composer resolves against the extensions that will really be there.
FROM ${FRANKENPHP_IMAGE} AS php
RUN install-php-extensions bcmath intl opcache pcntl pdo_pgsql redis-6.2.0 zip
RUN set -eux; \
    apt-get update; \
    apt-get upgrade -y --no-install-recommends; \
    dev=$(dpkg-query -W -f '${db:Status-Abbrev} ${binary:Package}\n' | awk '$1 == "ii" {print $2}' \
        | grep -E -- '-dev(:[a-z0-9]+)?$|^(gcc|g\+\+|cpp|make|autoconf|pkgconf|pkg-config|re2c|bison|libtool)(-[0-9]+)?(:[a-z0-9]+)?$' || true); \
    if [ -n "$dev" ]; then apt-get purge -y --auto-remove $dev; fi; \
    rm -rf /var/lib/apt/lists/*; \
    php -r 'foreach (["bcmath", "intl", "Zend OPcache", "pcntl", "pdo_pgsql", "redis", "zip"] as $e) { if (!extension_loaded($e)) { fwrite(STDERR, "missing PHP extension $e\n"); exit(1); } }'; \
    frankenphp version
COPY --from=composer /usr/bin/composer /usr/bin/composer

# PHP dependencies, without dev packages.
FROM php AS vendor
WORKDIR /app
COPY composer.json composer.lock ./
RUN composer install --no-dev --no-interaction --no-progress --prefer-dist --no-scripts --no-autoloader

# Front-end assets, when the app has any (Vite writes public/build).
FROM ${NODE_IMAGE} AS assets
WORKDIR /app
COPY . .
RUN if [ -f package-lock.json ]; then npm ci --no-audit --no-fund && npm run build; \
    else mkdir -p public/build; fi

FROM php AS app
WORKDIR /app
ENV APP_ENV=production \
    LOG_CHANNEL=stderr
# The code stays owned by root, read-only to the app; only storage/ and
# bootstrap/cache/ are the app's to write.
COPY . .
COPY --from=vendor /app/vendor ./vendor
COPY --from=assets /app/public/build ./public/build
RUN composer dump-autoload --no-dev --optimize --classmap-authoritative \
    && php artisan package:discover --ansi \
    && rm /usr/bin/composer \
    && setcap -r /usr/local/bin/frankenphp \
    && cp "$PHP_INI_DIR/php.ini-production" "$PHP_INI_DIR/php.ini" \
    && mkdir -p storage/framework/cache storage/framework/sessions storage/framework/views \
        storage/logs bootstrap/cache /config/caddy /data/caddy \
    && chown -R 33:33 storage bootstrap/cache /config /data

# The base image gives /usr/local/bin/frankenphp the file capability
# cap_net_bind_service (effective). With every capability dropped and no
# privilege escalation, as the app chart runs it, the kernel refuses to exec
# such a file ("operation not permitted"). Port 8080 doesn't need it, so the
# RUN above removes it.
USER 33:33
EXPOSE 8080
# Classic mode (one request per PHP run, like php-fpm): no Octane needed.
CMD ["frankenphp", "php-server", "--listen", ":8080", "--root", "/app/public"]

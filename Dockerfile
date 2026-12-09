# ptbdynamic tenant-repo template v2.1.0 (ptbdynamic/platform, templates/tenant-repo/Dockerfile).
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
# The php stage starts FROM the platform's PHP base image: FrankenPHP with
# the extensions below and Composer, Debian's fixes applied and headers and
# compilers purged, built daily by ptbdynamic/build-workflow php-base.yml
# (php-base/Dockerfile there) into the platform registry. Installing the
# extensions here took 61 s of every first build (ADR 0014). The shared
# build (v4.3.0 and later) is logged in to the registry, so the pull needs
# no secret; only the shared build can pull it, so build the image there,
# not on a laptop.
#
# Its tag moves daily, so Debian's fixes arrive without a change here; the
# apt-get upgrade below covers the hours since its last build, because the
# build's scan fails on any fixable critical or high CVE
# (docs/gotchas/containers/base-image-cves-between-releases.md). The image
# is therefore not reproducible from this file alone; the SBOM attached to
# each image records what it contains. A different PHP version or
# extension set: replace the php stage with php-base/Dockerfile's steps.
# The other base images are pinned by digest; bump the tag and the digest
# together.

ARG PHP_BASE_IMAGE=registry.tail7d447d.ts.net/platform/php-base:8.4-frankenphp1.14
ARG NODE_IMAGE=node:24.23.0-trixie-slim@sha256:83079001d4ca6bf276035aa1c7b819b9542fc87a858a4fdc52ccc014bbf92143

# PHP with the extensions the app needs. Same base for building and running,
# so Composer resolves against the extensions that will really be there.
FROM ${PHP_BASE_IMAGE} AS php
RUN set -eux; \
    apt-get update; \
    apt-get upgrade -y --no-install-recommends; \
    rm -rf /var/lib/apt/lists/*; \
    php -r 'foreach (["bcmath", "intl", "Zend OPcache", "pcntl", "pdo_pgsql", "redis", "zip"] as $e) { if (!extension_loaded($e)) { fwrite(STDERR, "missing PHP extension $e\n"); exit(1); } }'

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

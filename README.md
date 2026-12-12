# ptbdynamic tenant template

What a new tenant repo on the ptbdynamic platform starts from. The platform creates a tenant's repo from this one when the tenant's file (`tenants/<tenant>/tenant.yaml` in `ptbdynamic/platform`) is merged (ADR 0014); the first push builds the image and deploys it to staging and production, with no person in the path.

The app is a small Laravel app whose home page shows what the platform gives it: one row from its own PostgreSQL database, one value from its secret, an object written to and read from its own bucket, and a key in its own cache. Replace it with yours; keep the contract below.

## How it runs

- **Build:** every push to `main` runs `.github/workflows/build.yml` (from the platform's `templates/tenant-repo/`), which calls the platform's shared build workflow at a pinned commit. It builds `Dockerfile` for linux/arm64, scans it, pushes it to the platform registry by digest, signs it and attaches an SBOM, and writes the digest to `.platform/staging.yaml` (staging deploys it). The first build also writes it to `.platform/production.yaml`; later builds force-push `promote/production` with it instead.
- **Promote:** merging the PR "Promote to production" from `promote/production` deploys that digest to production, with no rebuild.
- **Deploy:** Argo CD renders the platform's app chart with `.platform/production.yaml` (and `.platform/staging.yaml` over it for staging). Each new `image` first runs `php artisan migrate --force` as a Job; then the Deployment `web` rolls out. Kyverno admits only images the shared workflow signed for this repo.
- **Secrets:** set your app's own secrets (a payment provider's key, a mail password) with `.platform/bin/platform secret set KEY` (the value from stdin, or asked, hidden), `secret list` and `secret unset KEY`, with `--env staging` for staging. It uses your GitHub token (`GITHUB_TOKEN`, or `gh auth token`) and needs admin or maintain on this repo. Values are write-only, and a change applies on the environment's next deploy. The file comes from the platform's `tenants/template/`; keep it unchanged.
- **Configuration from the platform** (environment variables): `DB_*`, `APP_KEY`, `AWS_*` (its own bucket), `REDIS_*` (its own prefix on the shared Valkey), and every key at OpenBao `tenants/<tenant>/app` (`tenants/<tenant>-staging/app` for staging).
- **Health:** `/up`.

## The contract

Serve HTTP on port 8080, answer `GET /up` when healthy, run as user 33 with no capabilities, `php artisan migrate --force` works with the same image, and take configuration from the environment. The platform's `tenants/README.md` has the rest.

## Locally

```sh
composer install
cp .env.example .env && php artisan key:generate
php artisan migrate
php artisan test
```

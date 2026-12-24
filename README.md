# app-docker

## Overview
This repository is a reusable local Docker starter for PHP web applications.

## Who this starter is for
This starter is a good fit for:
- PHP web applications running on **PHP-FPM**
- projects served by **Nginx**
- apps that use a **front controller** such as `public/index.php`
- projects that may optionally need local **MariaDB**, **PostgreSQL**, **Redis**, **Mailpit**, or **Adminer**

This starter may need adjustment for:
- plain PHP sites without front-controller routing
- projects using **Apache** instead of Nginx
- projects with unusual directory layouts or deployment assumptions

## Database modes
This starter supports two common database modes. The `cp` commands below overwrite an existing `.env`, so back it up first if you have customised it.

### MySQL / MariaDB mode
Use:
- `DB_DRIVER=mysql`
- `DB_HOST=mysql`
- Compose profile: `db`
- Sample settings: `cp .env.mysql .env`

### PostgreSQL mode
Use:
- `DB_DRIVER=pgsql`
- `DB_HOST=postgres`
- `INSTALL_PGSQL=true`
- Compose profile: `postgres`
- Sample settings: `cp .env.pgsql .env`

`INSTALL_PGSQL=true` installs the `pdo_pgsql` and `pgsql` PHP extensions when the image is built. The bundled `app/config/db.php` needs `pdo_pgsql` to connect in this mode. Rebuild the image after changing the setting (`docker compose build php`).

## Default services
- **web**: Nginx
- **php**: custom PHP-FPM image with Composer 2

## Optional services via Docker Compose profiles
- **mysql** (`db`): MariaDB database
- **postgres** (`postgres`): PostgreSQL database
- **redis** (`cache`): Redis cache/session store
- **mailpit** (`mail`, `tools`): local SMTP catcher and mail UI
- **adminer** (`tools`): lightweight database administration UI

## Architecture

```text
Browser
  |
  v
WEB_PORT -> nginx (web)
              |
              v
           php-fpm (php)
            |      \
            |       +--> Redis (redis, optional)
            |
            +----------> MariaDB (mysql, optional)
            |
            +----------> PostgreSQL (postgres, optional)
            |
            +----------> Mailpit SMTP (mailpit, optional)

Adminer UI  <- ADMINER_PORT (optional)
Mailpit UI  <- MAILPIT_UI_PORT (optional)
```

## Compose profiles
Start only the base web/PHP stack:

```bash
docker compose up -d --build
```

Add MariaDB:

```bash
docker compose --profile db up -d --build
```

Add PostgreSQL. For this and the next PostgreSQL command, use the PostgreSQL settings first (`cp .env.pgsql .env`), or the app still looks for MariaDB:

```bash
docker compose --profile postgres up -d --build
```

Add MariaDB + Redis + tools:

```bash
docker compose --profile db --profile cache --profile tools up -d --build
```

Add PostgreSQL + Redis + tools:

```bash
docker compose --profile postgres --profile cache --profile tools up -d --build
```

Add everything including SMTP testing:

```bash
docker compose --profile db --profile postgres --profile cache --profile mail --profile tools up -d --build
```

## Quick reset and rebuild

Use this sequence to test the full stack from a clean local state. This deletes all local database data (the `mysql_data` and `postgres_data` volumes) and overwrites `.env`. Back up `.env` first if you have customised it.

```bash
cp .env-dist .env
docker compose --profile db --profile postgres --profile cache --profile mail --profile tools down -v
docker compose build --no-cache
docker compose --profile db --profile postgres --profile cache --profile mail --profile tools up -d
docker compose ps
docker compose logs --tail=100 web php mysql postgres redis adminer mailpit
docker compose config
```

## Reusing this starter for a new project
1. Copy your application into `./app`.
2. Copy `.env-dist` to `.env`, or start from a sample for your database mode: `.env.mysql` or `.env.pgsql`.
3. Set `APP_DOCUMENT_ROOT` to match your app.
4. Choose the Compose profiles you need.
5. Choose the database mode that matches your app:
   - MariaDB/MySQL mode: `DB_DRIVER=mysql`, `DB_HOST=mysql`
   - PostgreSQL mode: `DB_DRIVER=pgsql`, `DB_HOST=postgres`, `INSTALL_PGSQL=true`
6. Enable optional PHP features if needed:
   - `INSTALL_XDEBUG=true`
   - `INSTALL_IMAGICK=true`
7. If the default Nginx template does not fit your app style, switch to one of the example templates in `docker/conf.d/examples/`.

## Composer
Composer runs inside the `php` container, in `/app`, so packages are installed into `./app/vendor`. Start the stack first.

Install the packages of an app that already has a `composer.json`:

```bash
docker compose exec php composer install
```

Add a package (this creates `composer.json` if there is none):

```bash
docker compose exec php composer require monolog/monolog
```

If you already have an image from before Composer was added, rebuild it first (`docker compose build php`, then `docker compose up -d`).

## Nginx template options
- `docker/conf.d/nginx.conf.template` — default front-controller template
- `docker/conf.d/examples/nginx.front-controller.conf.template` — explicit example for frameworks using `/index.php`
- `docker/conf.d/examples/nginx.plain-php.conf.template` — example for simpler PHP sites without front-controller fallback

## Validation checklist
To check every startup mode with one command, run:

```bash
make validate
```

It uses separate test containers and free ports, so your `.env`, running containers and database data are not touched. To check one mode, run for example `make validate MODE=db` (`base`, `db`, `postgres` or `full`).

The same script runs on GitHub for every pull request and every push to `master` (`.github/workflows/ci-smoke.yml`), together with a build of the optional PHP extensions.

To check the modes by hand, follow `docs/validation.md`. It has the commands for the base stack, MariaDB, PostgreSQL and the full stack, and the output each one should give.

## Documentation
- `docs/validation.md` — commands and expected output for checking each startup mode
- `docs/project-context.md` — persistent project knowledge and technical notes
- `docs/troubleshooting.md` — deeper troubleshooting steps and common fixes

# Validating the startup modes

`make validate` runs these checks automatically, except the Adminer logins, in separate test containers. Use the steps below to check a mode by hand.

Run these commands from the repository root to check that each startup mode in the README works. They assume the default ports from `.env-dist`.

The `cp` commands below overwrite `.env`. Back it up first if you have customised it.

`docker compose down` only stops the services of the profiles you pass to it. Pass the same `--profile` flags to `down` as to `up`, or the optional services keep running.

`docker compose down -v` also deletes the `mysql_data` and `postgres_data` volumes, so all local database data is lost. The steps below don't use `-v`. Add it only when you want a fresh database, for example to re-run your own MariaDB init scripts from `docker/db/`.

## App database check

This runs the app's own `app/config/db.php` inside the `php` container and reports whether it can connect with the current `DB_*` settings. It exits with 0 when connected and 1 otherwise.

```bash
docker compose exec php php -r 'require "/app/config/config.php"; require "/app/config/db.php"; echo $connection ? "connected\n" : "not connected: $connectionError\n"; exit($connection ? 0 : 1);'
```

The steps below call this "the app database check".

## 1. Base stack (web + php)

```bash
cp .env-dist .env
docker compose up -d --build
docker compose ps
docker compose logs --tail=200 web php
curl -s -o /dev/null -w '%{http_code}\n' http://localhost:8888/
```

Then run the app database check.

Expected:
- `docker compose ps` lists `web` and `php` as `Up`. Neither has a healthcheck, so they never show `healthy`.
- The logs contain `ready to handle connections` (php) and `Configuration complete; ready for start up` (web), and no fatal errors.
- `curl` prints `200`.
- The app database check prints `not connected: ... getaddrinfo for mysql failed` and exits with 1. This mode has no database, so that is expected.

## 2. MariaDB mode (`db` profile)

Adminer is in the `tools` profile, so start that profile too:

```bash
docker compose --profile db --profile tools up -d --build
docker compose --profile db --profile tools ps
```

Then run the app database check.

Expected:
- `mysql` shows `Up ... (healthy)` within about 30 seconds.
- The app database check prints `connected` and exits with 0.
- Adminer at http://localhost:8080 logs in with:

  | Field | Value |
  |---|---|
  | System | MySQL |
  | Server | `mysql` |
  | Username | `user` |
  | Password | `password` |
  | Database | `appname` |

Stop this mode before switching to PostgreSQL:

```bash
docker compose --profile db --profile tools down
```

## 3. PostgreSQL mode (`postgres` profile)

Switch to the PostgreSQL sample settings, which differ from `.env-dist` only in `DB_DRIVER=pgsql`, `DB_HOST=postgres` and `INSTALL_PGSQL=true`:

```bash
cp .env.pgsql .env
```

Then rebuild and start. `--build` is required, because `INSTALL_PGSQL` only takes effect when the PHP image is built.

```bash
docker compose --profile postgres --profile tools up -d --build
docker compose --profile postgres --profile tools ps
docker compose exec php php -m | grep -E '^(pdo_pgsql|pgsql)$'
```

Then run the app database check.

Expected:
- `postgres` shows `Up ... (healthy)`.
- `php -m` prints `pdo_pgsql` and `pgsql`. If it prints nothing, the image was not rebuilt; run the `up` command again with `--build`.
- The app database check prints `connected` and exits with 0.
- Adminer at http://localhost:8080 logs in with:

  | Field | Value |
  |---|---|
  | System | PostgreSQL |
  | Server | `postgres` |
  | Username | `user` |
  | Password | `password` |
  | Database | `appname` |

Stop this mode before the full stack:

```bash
docker compose --profile postgres --profile tools down
```

## 4. Full optional stack

This uses MariaDB as the app database again, so start from a fresh `.env`:

```bash
cp .env-dist .env
docker compose --profile db --profile postgres --profile cache --profile mail --profile tools up -d --build
docker compose --profile db --profile postgres --profile cache --profile mail --profile tools ps
docker compose exec redis redis-cli ping
curl -s -o /dev/null -w '%{http_code}\n' http://localhost:8080/
curl -s -o /dev/null -w '%{http_code}\n' http://localhost:8025/
```

Then run the app database check.

Expected:
- `ps` lists 7 services as `Up`: `web`, `php`, `mysql`, `postgres`, `redis`, `adminer` and `mailpit`. `mysql`, `postgres` and `mailpit` also show `(healthy)`.
- `redis-cli ping` prints `PONG`.
- Both `curl` commands print `200` (Adminer and the Mailpit UI).
- The app database check prints `connected` and exits with 0.

Stop everything:

```bash
docker compose --profile db --profile postgres --profile cache --profile mail --profile tools down
```

## Last run

All four modes passed `make validate` on 2026-12-24 with Docker Compose 2.27.

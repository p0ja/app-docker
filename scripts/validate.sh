#!/usr/bin/env bash
# Usage: scripts/validate.sh [base] [db] [postgres] [full]   (default: all four)
#
# Each mode runs in its own Compose project with its own volumes and free ports,
# so your .env, running containers and database data are not touched.
set -euo pipefail
cd "$(dirname "$0")/.."

unset COMPOSE_PROFILES COMPOSE_FILE COMPOSE_PROJECT_NAME
# Exported values override the env file; port 0 makes Docker pick a free port.
export WEB_PORT=0 MYSQL_PORT=0 POSTGRES_PORT=0 REDIS_PUBLISHED_PORT=0 \
    ADMINER_PORT=0 MAILPIT_SMTP_PORT=0 MAILPIT_UI_PORT=0

compose=()

fail() {
    echo "  FAIL  $1" >&2
    return 1
}

pass() {
    echo "  ok    $1"
}

cleanup() {
    local status=$?
    if [ "${#compose[@]}" -gt 0 ]; then
        if [ "$status" -ne 0 ]; then
            "${compose[@]}" ps -a >&2 || true
            "${compose[@]}" logs --tail=200 >&2 || true
        fi
        "${compose[@]}" down -v --rmi local >/dev/null 2>&1 || true
    fi
    exit "$status"
}

check_http() {
    local service=$1 port=$2 address
    address=$("${compose[@]}" port "$service" "$port")
    curl -fsS -o /dev/null --retry 10 --retry-delay 1 --retry-all-errors \
        "http://localhost:${address##*:}/" || fail "$service does not answer over HTTP"
    pass "$service answers over HTTP"
}

app_database_connects() {
    "${compose[@]}" exec -T php php -r '
        require "/app/config/config.php";
        require "/app/config/db.php";
        exit($connection ? 0 : 1);'
}

check_database() {
    local driver
    driver=$("${compose[@]}" exec -T php printenv DB_DRIVER)
    for _ in $(seq 10); do
        if app_database_connects; then
            pass "app connects to its database ($driver)"
            return
        fi
        sleep 2
    done
    fail "app cannot connect to its database ($driver)"
}

run_mode() {
    local mode=$1 env_file=.env-dist profiles=()
    case $mode in
        base) ;;
        db) env_file=.env.mysql profiles=(db tools) ;;
        postgres) env_file=.env.pgsql profiles=(postgres tools) ;;
        full) profiles=(db postgres cache mail tools) ;;
        *) echo "Unknown mode: $mode (use base, db, postgres or full)" >&2; exit 2 ;;
    esac

    echo "== $mode"
    compose=(docker compose -p "app-docker-validate-$mode" --env-file "$env_file")
    local profile
    for profile in "${profiles[@]}"; do
        compose+=(--profile "$profile")
    done

    "${compose[@]}" config --quiet
    pass "compose config is valid"
    "${compose[@]}" build --quiet php >/dev/null
    pass "php image builds"
    "${compose[@]}" up -d --wait --wait-timeout 180 --quiet-pull >/dev/null 2>&1 ||
        fail "services did not start"
    pass "services are up: $("${compose[@]}" ps --services | sort | paste -sd ' ')"
    check_http web 80
    "${compose[@]}" exec -T php composer --version >/dev/null 2>&1 || fail "Composer does not run"
    pass "Composer runs"

    if [ "$mode" != base ]; then
        check_database
        check_http adminer 8080
    fi
    if [ "$mode" = postgres ]; then
        local modules extension
        modules=$("${compose[@]}" exec -T php php -m)
        for extension in pdo_pgsql pgsql; do
            grep -qx "$extension" <<<"$modules" || fail "PHP extension $extension is missing"
        done
        pass "PostgreSQL extensions are loaded"
    fi
    if [ "$mode" = full ]; then
        [ "$("${compose[@]}" exec -T redis redis-cli ping)" = PONG ] || fail "Redis does not answer"
        pass "Redis answers"
        check_http mailpit 8025
    fi

    "${compose[@]}" down -v --rmi local >/dev/null 2>&1
    compose=()
}

trap cleanup EXIT
trap 'exit 130' INT TERM

if [ "$#" -eq 0 ]; then
    set -- base db postgres full
fi
for mode in "$@"; do
    run_mode "$mode"
done
echo "All checks passed: $*"

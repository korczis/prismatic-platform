#!/usr/bin/env bash
set -euo pipefail
# Test database management script for Prismatic Platform

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"

cd "$PROJECT_ROOT"

function help() {
    echo "Usage: $0 [command]"
    echo ""
    echo "Commands:"
    echo "  start       Start PostgreSQL test container"
    echo "  stop        Stop PostgreSQL test container"
    echo "  restart     Restart PostgreSQL test container"
    echo "  logs        Show PostgreSQL container logs"
    echo "  reset       Stop, remove volumes, and start fresh"
    echo "  setup       Create databases and run migrations"
    echo "  status      Check PostgreSQL container status"
    echo ""
}

function start() {
    echo "Starting PostgreSQL test container..."
    docker-compose -f docker-compose.test.yml up -d
    echo "Waiting for PostgreSQL to be ready..."
    sleep 5
    docker-compose -f docker-compose.test.yml exec -T postgres pg_isready -U postgres || {
        echo "PostgreSQL not ready yet, waiting longer..."
        sleep 10
        docker-compose -f docker-compose.test.yml exec -T postgres pg_isready -U postgres
    }
    echo "PostgreSQL is ready!"
}

function stop() {
    echo "Stopping PostgreSQL test container..."
    docker-compose -f docker-compose.test.yml down
    echo "PostgreSQL stopped."
}

function restart() {
    stop
    start
}

function logs() {
    docker-compose -f docker-compose.test.yml logs -f postgres
}

function reset() {
    echo "Resetting PostgreSQL test environment..."
    docker-compose -f docker-compose.test.yml down -v
    start
    setup
    echo "Reset complete!"
}

function setup() {
    echo "Setting up test databases..."
    echo "Creating databases and running migrations..."

    # Run migrations for both apps
    MIX_ENV=test mix ecto.create --quiet || true
    MIX_ENV=test mix ecto.migrate --quiet

    echo "Test databases ready!"
}

function status() {
    echo "PostgreSQL test container status:"
    docker-compose -f docker-compose.test.yml ps
    echo ""
    echo "Health check:"
    docker-compose -f docker-compose.test.yml exec -T postgres pg_isready -U postgres || echo "PostgreSQL is not ready"
}

case "${1:-}" in
    start)
        start
        ;;
    stop)
        stop
        ;;
    restart)
        restart
        ;;
    logs)
        logs
        ;;
    reset)
        reset
        ;;
    setup)
        setup
        ;;
    status)
        status
        ;;
    help|--help|-h)
        help
        ;;
    *)
        echo "Error: Unknown command '${1:-}'"
        echo ""
        help
        exit 1
        ;;
esac

#!/usr/bin/env bash
# =============================================================================
# Local CI Services Orchestration
# =============================================================================
#
# PURPOSE:
#   Start, stop, manage, and monitor local CI services (PostgreSQL, Meilisearch)
#   for isolated local testing without affecting dev/production.
#
# NOTE: Redis is intentionally NOT provisioned. Platform doctrine forbids Redis at
#   every layer ("NO Redis ever"); caching/persistence uses ETS -> DETS ->
#   Mnesia/Memento -> Cachex. Do not re-add a Redis service here.
#
# USAGE:
#   ./scripts/ci/local-ci-services.sh [COMMAND] [OPTIONS]
#
# COMMANDS:
#   up          Start all CI services
#   down        Gracefully stop all CI services
#   restart     Restart all CI services
#   status      Check health of all CI services
#   logs        Show real-time logs from all services
#   reset       DANGEROUS: Wipe all CI data (prompts for confirmation)
#   ps          Show running service containers
#   logs-tail   Follow service logs (same as 'logs')
#   clean       Stop and remove containers (keeps data)
#   nuke        DANGEROUS: Stop, remove containers AND delete data
#
# OPTIONS:
#   --service SERVICE       Operate on specific service (postgres, meilisearch)
#   --detach               Run services in background (default for 'up')
#   --no-detach            Run in foreground
#   --compose-file FILE    Use custom docker-compose file
#   --force                Skip confirmation prompts
#   --verbose              Verbose output
#   --help                 Show this help message
#
# EXAMPLES:
#   ./scripts/ci/local-ci-services.sh up                    # Start all
#   ./scripts/ci/local-ci-services.sh status               # Check health
#   ./scripts/ci/local-ci-services.sh logs                 # Show all logs
#   ./scripts/ci/local-ci-services.sh down                 # Stop all
#   ./scripts/ci/local-ci-services.sh reset --force        # Wipe data
#
# ENVIRONMENT ISOLATION:
#   - Database name: prismatic_ci_local (not dev/prod)
#   - Container names: prismatic_ci_* (not shared)
#   - Ports: 5432 (PostgreSQL), 7700 (Meilisearch)
#     All isolated via docker network prismatic_ci_network
#
# CONFIGURATION:
#   .gitlab-ci-local-env           Source env vars before starting
#   .gitlab-ci-local-variables.yml Example values (copy to actual)
#
# =============================================================================

set -euo pipefail

# Color definitions (ANSI-C quoting embeds the real ESC byte, so output renders
# correctly with both `echo -e` and plain `echo` across bash/zsh and macOS BSD echo)
RED=$'\033[0;31m'
GREEN=$'\033[0;32m'
YELLOW=$'\033[1;33m'
BLUE=$'\033[0;34m'
NC=$'\033[0m' # No Color

# Script configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
PROJECT_ROOT="${SCRIPT_DIR}"
COMPOSE_FILE="${PROJECT_ROOT}/docker-compose.test.yml"
ENV_FILE="${PROJECT_ROOT}/.gitlab-ci-local-env"
ENV_EXAMPLE="${PROJECT_ROOT}/.gitlab-ci-local-env.example"

# Service configuration
NETWORK_NAME="prismatic_ci_network"
DB_CONTAINER="prismatic_ci_postgres"
DB_PORT=5432
DB_NAME="prismatic_ci_local"

MEILISEARCH_CONTAINER="prismatic_ci_meilisearch"
MEILISEARCH_PORT=7700

# Global flags
VERBOSE=0
FORCE=0
DETACH=1  # Default: run in background
SERVICE_FILTER=""
DOCKER_COMPOSE=""

# =============================================================================
# UTILITY FUNCTIONS
# =============================================================================

log_info() {
    echo -e "${BLUE}[INFO]${NC} $*"
}

log_success() {
    echo -e "${GREEN}[✓]${NC} $*"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $*" >&2
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $*"
}

log_verbose() {
    [[ $VERBOSE -eq 1 ]] && echo -e "${BLUE}[DEBUG]${NC} $*"
}

# Check if docker/docker-compose are available
check_docker() {
    if ! command -v docker &> /dev/null; then
        log_error "Docker is not installed or not in PATH"
        exit 1
    fi

    if ! command -v docker-compose &> /dev/null; then
        if docker compose version &> /dev/null; then
            # Use "docker compose" instead of "docker-compose"
            DOCKER_COMPOSE="docker compose"
        else
            log_error "docker-compose is not installed or not in PATH"
            exit 1
        fi
    else
        DOCKER_COMPOSE="docker-compose"
    fi

    log_verbose "Using: $(which docker) and $DOCKER_COMPOSE"
}

# Check if compose file exists
check_compose_file() {
    if [[ ! -f "$COMPOSE_FILE" ]]; then
        log_error "Docker Compose file not found: $COMPOSE_FILE"
        exit 1
    fi
}

# Check port availability
check_port_available() {
    local port=$1
    local service=$2

    if command -v nc &> /dev/null; then
        if nc -z 127.0.0.1 "$port" 2>/dev/null; then
            log_warn "Port $port ($service) may already be in use. Check with: lsof -i :$port"
        fi
    elif command -v lsof &> /dev/null; then
        if lsof -i ":$port" &> /dev/null; then
            log_warn "Port $port ($service) may already be in use"
        fi
    fi
}

# Ensure environment file exists
ensure_env_file() {
    if [[ ! -f "$ENV_FILE" ]]; then
        if [[ -f "$ENV_EXAMPLE" ]]; then
            log_info "Creating $ENV_FILE from example..."
            cp "$ENV_EXAMPLE" "$ENV_FILE"
            log_success "Environment file created: $ENV_FILE"
        else
            log_warn "Environment file not found: $ENV_FILE"
            log_warn "You may want to create it from: $ENV_EXAMPLE"
        fi
    fi
}

# Load environment variables
load_env() {
    if [[ -f "$ENV_FILE" ]]; then
        log_verbose "Loading environment from: $ENV_FILE"
        # Parse KEY=VALUE lines explicitly. WHY parameter expansion instead of
        # `IFS='=' read`: split on the FIRST '=' only (key="${line%%=*}") and keep
        # the entire remainder verbatim (value="${line#*=}"). This is unambiguous
        # for values that themselves contain '=' (database URLs, base64 tokens,
        # query strings), which a multi-field read can obscure.
        local line key value
        while IFS= read -r line || [[ -n "$line" ]]; do
            # Skip comments and blank lines
            [[ "$line" =~ ^[[:space:]]*# ]] && continue
            [[ -z "${line//[[:space:]]/}" ]] && continue
            # Require a KEY=VALUE shape
            [[ "$line" != *=* ]] && continue

            key="${line%%=*}"
            value="${line#*=}"
            # Trim surrounding whitespace and a leading 'export ' from the key
            key="${key#"${key%%[![:space:]]*}"}"
            key="${key%"${key##*[![:space:]]}"}"
            key="${key#export }"

            # Strip one layer of surrounding double or single quotes so that
            # KEY="postgres://..." exports the bare value, not literal quotes.
            case "$value" in
                \"*\") value="${value#\"}"; value="${value%\"}" ;;
                \'*\') value="${value#\'}"; value="${value%\'}" ;;
            esac

            if [[ -n "$value" ]]; then
                export "$key"="$value"
                log_verbose "  $key=${value:0:50}"
            fi
        done < "$ENV_FILE"
    fi
}

# =============================================================================
# DOCKER COMPOSE OPERATIONS
# =============================================================================

# Get compose command with proper docker/docker-compose selection
dc_cmd() {
    echo "$DOCKER_COMPOSE -f $COMPOSE_FILE"
}

# Get service filter (optional --service flag)
service_filter() {
    if [[ -n "$SERVICE_FILTER" ]]; then
        echo "$SERVICE_FILTER"
    fi
}

# =============================================================================
# SERVICE OPERATIONS
# =============================================================================

cmd_up() {
    log_info "Starting CI services..."
    check_docker
    check_compose_file
    load_env

    # Check port availability
    log_verbose "Checking port availability..."
    check_port_available "$DB_PORT" "PostgreSQL"
    check_port_available "$MEILISEARCH_PORT" "Meilisearch"

    local detach_flag=""
    [[ $DETACH -eq 1 ]] && detach_flag="-d"

    log_info "Pulling latest images..."
    # Respect --service filter (if set); otherwise pull all known services.
    $(dc_cmd) pull $(service_filter) 2>/dev/null || true

    log_info "Starting services (docker-compose up)..."
    if [[ $DETACH -eq 1 ]]; then
        $(dc_cmd) up $detach_flag $(service_filter)
        sleep 3
        cmd_status
    else
        $(dc_cmd) up $(service_filter)
    fi
}

cmd_down() {
    log_info "Stopping CI services..."
    check_docker
    check_compose_file

    $(dc_cmd) down --remove-orphans $(service_filter) || true
    log_success "CI services stopped"
}

cmd_restart() {
    log_info "Restarting CI services..."
    cmd_down
    sleep 2
    cmd_up
}

cmd_status() {
    log_info "Checking CI services health..."
    check_docker
    check_compose_file

    echo ""
    echo -e "${BLUE}═══════════════════════════════════════════════════════════${NC}"
    echo -e "${BLUE}SERVICE STATUS${NC}"
    echo -e "${BLUE}═══════════════════════════════════════════════════════════${NC}"

    # PostgreSQL
    echo ""
    echo -e "${BLUE}PostgreSQL${NC}"
    if $(dc_cmd) exec -T postgres pg_isready -U postgres &> /dev/null; then
        log_success "PostgreSQL is RUNNING (localhost:$DB_PORT)"
        echo "  Database: $DB_NAME"
        echo "  URL: postgres://postgres@localhost:$DB_PORT/$DB_NAME"
    else
        log_error "PostgreSQL is NOT RUNNING or NOT HEALTHY"
    fi

    # Meilisearch
    echo ""
    echo -e "${BLUE}Meilisearch${NC}"
    if curl -sf http://localhost:$MEILISEARCH_PORT/health &> /dev/null; then
        log_success "Meilisearch is RUNNING (http://localhost:$MEILISEARCH_PORT)"
        echo "  Health: $(curl -s http://localhost:$MEILISEARCH_PORT/health | grep -o '"status":"[^"]*' | cut -d'"' -f4)"
    else
        log_error "Meilisearch is NOT RUNNING or NOT HEALTHY"
    fi

    echo ""
    echo -e "${BLUE}═══════════════════════════════════════════════════════════${NC}"
    echo -e "${BLUE}HEALTH CHECK ENDPOINTS${NC}"
    echo -e "${BLUE}═══════════════════════════════════════════════════════════${NC}"
    echo "PostgreSQL:   postgres://localhost:$DB_PORT/$DB_NAME"
    echo "Meilisearch:  http://localhost:$MEILISEARCH_PORT/health"
    echo ""
}

cmd_logs() {
    log_info "Streaming CI services logs (press Ctrl+C to stop)..."
    check_docker
    check_compose_file

    $(dc_cmd) logs -f $(service_filter)
}

cmd_logs_tail() {
    # Alias for logs
    cmd_logs
}

cmd_ps() {
    log_info "Running CI service containers..."
    check_docker
    check_compose_file

    echo ""
    $(dc_cmd) ps $(service_filter)
    echo ""
}

cmd_reset() {
    log_warn "DANGEROUS: This will delete all CI database data"
    log_warn "Affected:"
    log_warn "  - PostgreSQL database: $DB_NAME"
    log_warn "  - Meilisearch indexes"
    echo ""

    if [[ $FORCE -eq 0 ]]; then
        read -r -p "Type 'yes' to confirm data deletion: " confirm
        if [[ "$confirm" != "yes" ]]; then
            log_info "Cancelled"
            return 0
        fi
    fi

    log_info "Resetting CI services data..."
    check_docker
    check_compose_file

    # Stop services
    cmd_down

    # Remove volumes
    log_info "Removing Docker volumes..."
    $(dc_cmd) down -v || true

    # Recreate with clean data
    log_info "Starting fresh services..."
    cmd_up

    log_success "CI services reset to clean state"
}

cmd_clean() {
    log_info "Cleaning CI services (stops and removes containers, keeps data)..."
    check_docker
    check_compose_file

    $(dc_cmd) down $(service_filter)
    log_success "CI containers cleaned"
}

cmd_nuke() {
    log_error "NUCLEAR OPTION: This will DELETE everything including data"
    log_error "Affected:"
    log_error "  - All CI containers"
    log_error "  - All CI volumes (database, cache, indexes)"
    log_error "  - All CI network configurations"
    echo ""

    if [[ $FORCE -eq 0 ]]; then
        read -r -p "Type 'NUKE-EVERYTHING' to confirm: " confirm
        if [[ "$confirm" != "NUKE-EVERYTHING" ]]; then
            log_info "Cancelled"
            return 0
        fi
    fi

    log_error "NUKING CI infrastructure..."
    check_docker
    check_compose_file

    $(dc_cmd) down -v --remove-orphans || true

    # Remove network if it exists
    docker network rm "$NETWORK_NAME" 2>/dev/null || true

    log_success "CI infrastructure completely removed"
}

cmd_help() {
    cat << 'EOF'
Local CI Services Orchestration

USAGE:
  ./scripts/ci/local-ci-services.sh [COMMAND] [OPTIONS]

COMMANDS:
  up              Start all CI services (PostgreSQL, Meilisearch)
  down            Gracefully stop all CI services
  restart         Restart all CI services (stop → start)
  status          Check health status of all services
  logs            Stream real-time logs from all services
  logs-tail       Follow service logs (alias for 'logs')
  ps              List running service containers
  clean           Stop and remove containers (keeps data volumes)
  reset           DANGEROUS: Stop services and delete all data
  nuke            NUCLEAR: Delete everything including containers, volumes, network
  help            Show this help message

OPTIONS:
  --service SERVICE       Operate on single service:
                          postgres | meilisearch
  --detach               Run in background (default for 'up')
  --no-detach            Run in foreground
  --compose-file FILE    Use custom docker-compose file
  --force                Skip confirmation prompts
  --verbose              Enable verbose/debug output
  --help                 Show this help message

EXAMPLES:
  # Start all services
  ./scripts/ci/local-ci-services.sh up

  # Check service health
  ./scripts/ci/local-ci-services.sh status

  # View logs
  ./scripts/ci/local-ci-services.sh logs

  # Restart a single service (e.g. Meilisearch)
  ./scripts/ci/local-ci-services.sh restart --service meilisearch

  # Clean up containers (keep data)
  ./scripts/ci/local-ci-services.sh clean

  # Wipe all data
  ./scripts/ci/local-ci-services.sh reset --force

  # Complete removal
  ./scripts/ci/local-ci-services.sh nuke --force

SERVICE DETAILS:

PostgreSQL (TimescaleDB):
  Host:     localhost:5432
  Database: prismatic_ci_local
  User:     postgres (default)
  Port:     5432
  Health:   via pg_isready command

Meilisearch:
  Host:     http://localhost:7700
  Health:   http://localhost:7700/health
  Port:     7700

ENVIRONMENT CONFIGURATION:
  Env file:      .gitlab-ci-local-env
  Env example:   .gitlab-ci-local-env.example
  Compose file:  docker-compose.test.yml

NETWORK ISOLATION:
  Network:  prismatic_ci_network (isolated from dev/prod)
  Database: prismatic_ci_local (not dev or production)
  Containers: prismatic_ci_* (prefixed for clarity)

TROUBLESHOOTING:
  Port conflicts:
    macOS:    lsof -i :PORT (e.g., lsof -i :5432)
    Linux:    netstat -tlnp | grep :PORT
    Windows:  netstat -ano | findstr :PORT

  Docker daemon not running:
    macOS:    open -a Docker
    Linux:    systemctl start docker
    Windows:  Start Docker Desktop

  Permission denied:
    Add user to docker group: sudo usermod -aG docker $USER
    Then log out and back in

  Clean up everything (except network):
    docker ps -a --filter "name=prismatic_ci" -q | xargs docker rm -fv

EOF
}

# =============================================================================
# ARGUMENT PARSING
# =============================================================================

parse_args() {
    local command="${1:-help}"

    # Parse global options and command
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --verbose)
                VERBOSE=1
                shift
                ;;
            --force)
                FORCE=1
                shift
                ;;
            --service)
                SERVICE_FILTER="$2"
                shift 2
                ;;
            --detach)
                DETACH=1
                shift
                ;;
            --no-detach)
                DETACH=0
                shift
                ;;
            --compose-file)
                COMPOSE_FILE="$2"
                shift 2
                ;;
            --help|-h)
                cmd_help
                exit 0
                ;;
            help)
                cmd_help
                exit 0
                ;;
            up|down|restart|status|logs|logs-tail|ps|clean|reset|nuke)
                command="$1"
                shift
                ;;
            *)
                log_error "Unknown option or command: $1"
                cmd_help
                exit 1
                ;;
        esac
    done

    # Execute command
    case "$command" in
        up)
            cmd_up
            ;;
        down)
            cmd_down
            ;;
        restart)
            cmd_restart
            ;;
        status)
            cmd_status
            ;;
        logs|logs-tail)
            cmd_logs
            ;;
        ps)
            cmd_ps
            ;;
        clean)
            cmd_clean
            ;;
        reset)
            cmd_reset
            ;;
        nuke)
            cmd_nuke
            ;;
        help|--help)
            cmd_help
            exit 0
            ;;
        *)
            log_error "Unknown command: $command"
            cmd_help
            exit 1
            ;;
    esac
}

# =============================================================================
# MAIN ENTRY POINT
# =============================================================================

main() {
    # Check prerequisites
    ensure_env_file

    # Parse and execute
    parse_args "$@"
}

# Run main function
main "$@"
